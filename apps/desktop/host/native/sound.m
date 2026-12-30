#import "sound.h"
#import <AVFoundation/AVFoundation.h>
#include <arpa/inet.h>

// ScreenCaptureKit provides stereo float PCM. Feed the system Opus encoder
// 20 ms of mono at a time, independently of the display frame cadence.
@implementation SystemSound {
    AVAudioConverter *encoder;
    AVAudioPCMBuffer *pcm;
    AVAudioCompressedBuffer *opus;
    NSMutableArray<NSData *> *queue;
    uint32_t timestamp;
    BOOL failed;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    AVAudioFormat *input = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:1];
    AVAudioFormat *output = [[AVAudioFormat alloc] initWithSettings:@{
        AVFormatIDKey:@(kAudioFormatOpus), AVSampleRateKey:@48000, AVNumberOfChannelsKey:@1,
        AVEncoderBitRateKey:@64000
    }];
    encoder = [[AVAudioConverter alloc] initFromFormat:input toFormat:output];
    if (!encoder || encoder.maximumOutputPacketSize <= 0) return nil;
    pcm = [[AVAudioPCMBuffer alloc] initWithPCMFormat:input frameCapacity:960];
    opus = [[AVAudioCompressedBuffer alloc] initWithFormat:output packetCapacity:1
        maximumPacketSize:encoder.maximumOutputPacketSize];
    queue = [NSMutableArray array];
    return self;
}

- (void)encode {
    __block BOOL supplied = NO;
    AVAudioConverterOutputStatus status = [encoder convertToBuffer:opus error:nil
        withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount requested, AVAudioConverterInputStatus *state) {
            if (supplied) { *state = AVAudioConverterInputStatus_NoDataNow; return nil; }
            supplied = YES;
            *state = AVAudioConverterInputStatus_HaveData;
            return self->pcm;
        }];
    pcm.frameLength = 0;
    if (status != AVAudioConverterOutputStatus_HaveData || opus.packetCount != 1 ||
        !opus.byteLength || opus.byteLength > 1200) {
        @synchronized(self) { failed = YES; }
        return;
    }
    uint32_t stamp = htonl(timestamp);
    timestamp += 960;
    NSMutableData *packet = [NSMutableData dataWithBytes:&stamp length:4];
    [packet appendBytes:opus.data length:opus.byteLength];
    @synchronized(self) {
        if (queue.count >= 5) [queue removeObjectAtIndex:0];
        [queue addObject:packet];
    }
}

- (void)appendLeft:(const float *)left right:(const float *)right count:(size_t)count {
    while (count) {
        size_t n = MIN(count,960-pcm.frameLength);
        float *out = pcm.floatChannelData[0]+pcm.frameLength;
        for (size_t i=0; i<n; i++) out[i] = (left[i]+right[i])*0.5f;
        pcm.frameLength += n;
        left += n;
        right += n;
        count -= n;
        if (pcm.frameLength == 960) [self encode];
    }
}

- (void)capture:(CMSampleBufferRef)sample {
    const AudioStreamBasicDescription *format = CMAudioFormatDescriptionGetStreamBasicDescription(CMSampleBufferGetFormatDescription(sample));
    if (!format || format->mFormatID != kAudioFormatLinearPCM || format->mSampleRate != 48000 ||
        !(format->mFormatFlags & kAudioFormatFlagIsFloat) || format->mBitsPerChannel != 32 ||
        format->mChannelsPerFrame != 2 || !(format->mFormatFlags & kAudioFormatFlagIsNonInterleaved)) {
        @synchronized(self) { failed = YES; }
        return;
    }
    struct { UInt32 count; AudioBuffer buffers[2]; } list = {0};
    CMBlockBufferRef block = NULL;
    if (CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sample,NULL,(AudioBufferList *)&list,
        sizeof list,NULL,NULL,0,&block)) return;
    if (list.count == 2 && list.buffers[0].mData && list.buffers[1].mData) {
        size_t n = MIN(list.buffers[0].mDataByteSize,list.buffers[1].mDataByteSize)/sizeof(float);
        [self appendLeft:list.buffers[0].mData right:list.buffers[1].mData count:n];
    }
    if (block) CFRelease(block);
}

- (int32_t)read:(uint8_t *)bytes capacity:(size_t)capacity {
    @synchronized(self) {
        NSData *packet = queue.firstObject;
        if (failed || packet.length > capacity) return -1;
        if (!packet) return 0;
        [packet getBytes:bytes length:packet.length];
        [queue removeObjectAtIndex:0];
        return (int32_t)packet.length;
    }
}
@end
