#import <AVFoundation/AVFoundation.h>
#import <VideoToolbox/VideoToolbox.h>
#include <arpa/inet.h>

// One decoder per approved stream. P pictures reference earlier frames, so
// only replace the format/session at a keyframe with different SPS or PPS.
@interface ViewerPlayback : NSObject {
@public
    VTDecompressionSessionRef decoder;
    CMVideoFormatDescriptionRef format;
    CVPixelBufferRef pixels;
    BOOL fresh;
    BOOL needsIDR;
    AVAudioConverter *converter;
    AVAudioPlayerNode *player;
    AVAudioEngine *engine;
    NSUInteger queued;
}
@end

@implementation ViewerPlayback
- (void)dealloc {
    [player stop];
    [engine stop];
    if (decoder) {
        VTDecompressionSessionInvalidate(decoder);
        CFRelease(decoder);
    }
    if (format) CFRelease(format);
    CVPixelBufferRelease(pixels);
}

- (BOOL)configure:(const uint8_t **)sets sizes:(size_t *)sizes {
    CMVideoFormatDescriptionRef next = NULL;
    if (!sizes[0] || !sizes[1] || CMVideoFormatDescriptionCreateFromH264ParameterSets(
            NULL,2,sets,sizes,4,&next)) return NO;
    CMVideoDimensions dims = CMVideoFormatDescriptionGetDimensions(next);
    if (dims.width <= 0 || dims.height <= 0 || dims.width > 8192 || dims.height > 8192 ||
        (int64_t)dims.width*dims.height > 33554432) { CFRelease(next); return NO; }
    if (decoder && !needsIDR && CMFormatDescriptionEqual(format,next)) { CFRelease(next); return YES; }
    NSDictionary *attrs = @{
        (__bridge id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),
        (__bridge id)kCVPixelBufferMetalCompatibilityKey:@YES,
        (__bridge id)kCVPixelBufferIOSurfacePropertiesKey:@{}
    };
    VTDecompressionSessionRef vt = NULL;
    if (VTDecompressionSessionCreate(NULL,next,NULL,(__bridge CFDictionaryRef)attrs,NULL,&vt)) {
        CFRelease(next);
        return NO;
    }
    VTSessionSetProperty(vt,kVTDecompressionPropertyKey_RealTime,kCFBooleanTrue);
    if (decoder) {
        VTDecompressionSessionInvalidate(decoder);
        CFRelease(decoder);
    }
    if (format) CFRelease(format);
    format = next;
    decoder = vt;
    needsIDR = NO;
    return YES;
}

- (BOOL)decode:(const uint8_t *)bytes length:(size_t)n {
    if (n < 5 || n > 4194304) return NO;
    const uint8_t *sets[2] = {0};
    size_t sizes[2] = {0};
    NSMutableData *avcc = [NSMutableData dataWithCapacity:n];
    BOOL idr = NO;
    for (size_t pos = 0; pos < n;) {
        if (pos+5 > n || memcmp(bytes+pos,"\0\0\0\1",4)) return NO;
        size_t start = pos+4;
        pos = start+1;
        while (pos+4 <= n && memcmp(bytes+pos,"\0\0\0\1",4)) pos++;
        if (pos+4 > n) pos = n;
        unsigned type = bytes[start]&31;
        size_t len = pos-start;
        if (type == 7 || type == 8) {
            sets[type-7] = bytes+start;
            sizes[type-7] = len;
        } else if (type == 1 || type == 5) {
            idr |= type == 5;
            uint32_t be = htonl((uint32_t)len);
            [avcc appendBytes:&be length:4];
            [avcc appendBytes:bytes+start length:len];
        }
    }
    if (idr && ![self configure:sets sizes:sizes]) return NO;
    size_t size = avcc.length;
    if (!decoder || needsIDR || !size) return NO;
    CMBlockBufferRef block = NULL;
    CMSampleBufferRef sample = NULL;
    if (CMBlockBufferCreateWithMemoryBlock(NULL,NULL,size,NULL,NULL,0,size,0,&block)) return NO;
    OSStatus status = CMBlockBufferReplaceDataBytes(avcc.bytes,block,0,size);
    if (!status) status = CMSampleBufferCreateReady(NULL,block,format,1,0,NULL,1,&size,&sample);
    CFRelease(block);
    if (status) return NO;
    __block BOOL ok = NO;
    // No temporal or async flags. The callback completes before returning.
    status = VTDecompressionSessionDecodeFrameWithOutputHandler(decoder,sample,0,NULL,
        ^(OSStatus err, VTDecodeInfoFlags flags, CVImageBufferRef image, CMTime pts, CMTime duration) {
            if (err || !image || (flags & kVTDecodeInfo_FrameDropped)) return;
            CVPixelBufferRelease(self->pixels);
            self->pixels = CVPixelBufferRetain(image);
            self->fresh = YES;
            ok = YES;
        });
    CFRelease(sample);
    return !status && ok;
}

- (BOOL)audio:(const uint8_t *)bytes length:(size_t)n {
    if (!n || n > 1200) return NO;
    if (!engine) {
        AVAudioFormat *input = [[AVAudioFormat alloc] initWithSettings:@{
            AVFormatIDKey:@(kAudioFormatOpus),AVSampleRateKey:@48000,AVNumberOfChannelsKey:@1
        }];
        AVAudioFormat *pcm = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:1];
        converter = [[AVAudioConverter alloc] initFromFormat:input toFormat:pcm];
        if (!converter) return NO;
        engine = [AVAudioEngine new];
        player = [AVAudioPlayerNode new];
        [engine attachNode:player];
        [engine connect:player to:engine.mainMixerNode format:pcm];
        if (![engine startAndReturnError:nil]) return NO;
        [player play];
    }
    if (!engine.running) return NO;
    @synchronized(self) { if (queued >= 6) return YES; }
    AVAudioCompressedBuffer *packet = [[AVAudioCompressedBuffer alloc]
        initWithFormat:converter.inputFormat packetCapacity:1 maximumPacketSize:1200];
    memcpy(packet.data,bytes,n);
    packet.byteLength = (uint32_t)n;
    packet.packetCount = 1;
    if (packet.packetDescriptions) packet.packetDescriptions[0] = (AudioStreamPacketDescription){0,960,(uint32_t)n};
    AVAudioPCMBuffer *pcm = [[AVAudioPCMBuffer alloc] initWithPCMFormat:converter.outputFormat frameCapacity:960];
    __block BOOL used = NO;
    [converter convertToBuffer:pcm error:nil withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount count, AVAudioConverterInputStatus *state) {
        if (used) { *state = AVAudioConverterInputStatus_NoDataNow; return nil; }
        used = YES;
        *state = AVAudioConverterInputStatus_HaveData;
        return packet;
    }];
    if (!pcm.frameLength) return NO;
    @synchronized(self) { queued++; }
    __weak ViewerPlayback *weak = self;
    [player scheduleBuffer:pcm completionHandler:^{
        ViewerPlayback *owner = weak;
        if (owner) @synchronized(owner) { owner->queued--; }
    }];
    return YES;
}
@end

void *viewer_player_open(void) { return (__bridge_retained void *)[ViewerPlayback new]; }
void viewer_player_close(void *handle) { (void)CFBridgingRelease(handle); }

void viewer_player_video(void *handle, const uint8_t *bytes, size_t n) {
    @autoreleasepool {
        ViewerPlayback *p = (__bridge ViewerPlayback *)handle;
        if (![p decode:bytes length:n]) p->needsIDR = YES;
    }
}
void *viewer_player_pixels(void *handle, uint8_t force) {
    ViewerPlayback *p = (__bridge ViewerPlayback *)handle;
    if (!force && !p->fresh) return NULL;
    p->fresh = NO;
    return p->pixels;
}
int32_t viewer_player_audio(void *handle, const uint8_t *bytes, size_t n, uint8_t volume) {
    @autoreleasepool {
        ViewerPlayback *p = (__bridge ViewerPlayback *)handle;
        BOOL ok = [p audio:bytes length:n];
        p->player.volume = volume/100.0f;
        return ok;
    }
}
