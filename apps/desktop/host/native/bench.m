#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Metal/Metal.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>

static uint64_t nowNS(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC); }

static void drawPattern(unsigned marker, unsigned choice) {
    [NSColor.blackColor setFill];
    NSRectFill(NSMakeRect(0, 0, 960, 540));
    [NSColor.whiteColor setFill];
    unsigned value = marker | (choice << 11);
    for (int i = 0; i < 16; ++i)
        if (value & (1 << i)) NSRectFill(NSMakeRect(i*60, 135, 60, 270));
    unsigned number = !choice ? 0 : choice % 2 ? 17 : 42;
    NSString *label = [NSString stringWithFormat:@"%04u     %02u", marker, number];
    [label drawAtPoint:NSMakePoint(40, 12) withAttributes:@{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:76 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: NSColor.whiteColor
    }];
    [(number == 17 ? NSColor.blackColor : number == 42 ? NSColor.whiteColor : NSColor.grayColor) setFill];
    NSRectFill(NSMakeRect(0, 405, 960, 135));
}

// Extract only the actual window's center samples. Reject ambiguous bits or
// a choice field that disagrees with the five bit ID.
static int readPattern(CVPixelBufferRef pixels) {
    if (CVPixelBufferGetWidth(pixels) != 1920 || CVPixelBufferGetHeight(pixels) != 1080 ||
        CVPixelBufferGetPixelFormatType(pixels) != kCVPixelFormatType_32BGRA ||
        CVPixelBufferLockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly)) return -1;
    const uint8_t *base = CVPixelBufferGetBaseAddress(pixels);
    size_t stride = CVPixelBufferGetBytesPerRow(pixels);
    int bits = 0;
    BOOL valid = base != NULL;
    for (int i = 0; valid && i < 16; ++i) {
        uint8_t p = base[540*stride + (120*i+60)*4];
        if (p >= 200) bits |= 1 << i;
        else if (p > 55) valid = NO;
    }
    int choice = bits >> 11;
    for (int i = 0; valid && i < 16; ++i) {
        uint8_t p = base[945*stride + (120*i+60)*4];
        valid = !choice ? (p >= 75 && p <= 180) : choice % 2 ? p <= 55 : p >= 200;
    }
    CVPixelBufferUnlockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly);
    return valid && choice <= 18 && (bits & 2047) <= 1080 ? bits : -1;
}

// Each frame is independently decodable. Keep every VCL slice in Annex B.
static NSData *annexB(CMSampleBufferRef sample) {
    CMFormatDescriptionRef format = CMSampleBufferGetFormatDescription(sample);
    CMBlockBufferRef block = CMSampleBufferGetDataBuffer(sample);
    if (!format || !block) return nil;
    NSMutableData *data = [NSMutableData data];
    const uint8_t prefix[] = {0, 0, 0, 1};
    for (int i = 0; i < 2; ++i) {
        const uint8_t *bytes;
        size_t size;
        int length;
        if (CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, i, &bytes, &size, NULL, &length)
            || length != 4 || !size || size > 4096 || (bytes[0] & 31) != 7+i) return nil;
        if (!i && (size < 4 || bytes[1] != 0x42 || !(bytes[2] & 0x40) || bytes[3] != 42)) return nil;
        [data appendBytes:prefix length:4];
        [data appendBytes:bytes length:size];
    }
    size_t total = CMBlockBufferGetDataLength(block);
    if (total > 262144) return nil;
    BOOL found = NO;
    for (size_t at = 0; at < total;) {
        uint32_t size;
        uint8_t type;
        if (total-at < 5 || CMBlockBufferCopyDataBytes(block, at, 4, &size)
            || CMBlockBufferCopyDataBytes(block, at+4, 1, &type)) return nil;
        at += 4;
        size = CFSwapInt32BigToHost(size);
        if (!size || size > total-at) return nil;
        if ((type & 31) == 5) {
            [data appendBytes:prefix length:4];
            size_t offset = data.length;
            data.length += size;
            if (CMBlockBufferCopyDataBytes(block, at, size, (uint8_t *)data.mutableBytes + offset)) return nil;
            found = YES;
        }
        at += size;
    }
    return found ? data : nil;
}

@interface BenchSample : NSObject
@property NSData *bytes;
@property uint64_t captured;
@property int bits;
@end
@implementation BenchSample
@end

@interface BenchHost : NSObject <SCStreamOutput, SCStreamDelegate> {
@public
    NSWindow *window;
    CAMetalLayer *layer;
    id<MTLCommandQueue> commands;
    id<MTLBuffer> bitmap;
    NSGraphicsContext *graphics;
    SCStream *stream;
    VTCompressionSessionRef encoder;
    dispatch_queue_t queue;
    NSMutableArray<BenchSample *> *ready;
    CADisplayLink *link;
    id activity;
    BOOL stopped, tick, started;
    int64_t index;
}
@end

@implementation BenchHost
- (BOOL)preparePattern {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    commands = [device newCommandQueue];
    bitmap = [device newBufferWithLength:1920*1080*4 options:MTLResourceStorageModeShared];
    if (!commands || !bitmap) return NO;
    CGColorSpaceRef colors = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(bitmap.contents, 1920, 1080, 8, 1920*4,
        colors, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(colors);
    if (!context) return NO;
    CGContextTranslateCTM(context, 0, 1080);
    CGContextScaleCTM(context, 2, -2);
    graphics = [NSGraphicsContext graphicsContextWithCGContext:context flipped:YES];
    CGContextRelease(context);
    layer = [CAMetalLayer layer];
    layer.device = device;
    layer.framebufferOnly = NO;
    layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    layer.contentsScale = window.backingScaleFactor;
    layer.drawableSize = CGSizeMake(1920, 1080);
    NSView *surface = [[NSView alloc] initWithFrame:window.contentView.bounds];
    surface.layer = layer;
    surface.wantsLayer = YES;
    [window.contentView addSubview:surface];
    return graphics && layer;
}

// Queue each marker on the display synced Metal layer. The CPU can reuse
// the bitmap after the upload completes, independently of screen capture.
- (BOOL)present:(unsigned)marker choice:(unsigned)choice {
    id<CAMetalDrawable> drawable = [layer nextDrawable];
    id<MTLCommandBuffer> command = [commands commandBuffer];
    id<MTLBlitCommandEncoder> blit = [command blitCommandEncoder];
    if (!blit || drawable.texture.width != 1920 || drawable.texture.height != 1080) return NO;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = graphics;
    drawPattern(marker, choice);
    [NSGraphicsContext restoreGraphicsState];
    [blit copyFromBuffer:bitmap sourceOffset:0 sourceBytesPerRow:1920*4 sourceBytesPerImage:1920*1080*4
        sourceSize:MTLSizeMake(1920, 1080, 1) toTexture:drawable.texture destinationSlice:0
        destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
    [blit endEncoding];
    if (marker) [command presentDrawable:drawable atTime:link.targetTimestamp];
    else [command presentDrawable:drawable];
    [command commit];
    [command waitUntilCompleted];
    return command.status == MTLCommandBufferStatusCompleted;
}

- (void)refresh:(CADisplayLink *)sender { tick = YES; }
- (void)stream:(SCStream *)sender didStopWithError:(NSError *)error {
    @synchronized(self) { stopped = YES; }
}
- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    uint64_t captured = nowNS();
    NSArray *info = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, false);
    NSNumber *state = info.firstObject[SCStreamFrameInfoStatus];
    if (!state || state.integerValue != SCFrameStatusComplete) return;
    CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
    int bits = pixels ? readPattern(pixels) : -1;
    @synchronized(self) {
        if (bits < 0) stopped = YES;
        if (stopped) return;
        started = YES;
    }
    BenchSample *frame = [BenchSample new];
    frame.captured = captured;
    frame.bits = bits;
    OSStatus result = VTCompressionSessionEncodeFrameWithOutputHandler(encoder, pixels,
        CMTimeMake(++index, 60), CMTimeMake(1, 60), NULL, NULL,
        ^(OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef output) {
            frame.bytes = status || !output || (flags & kVTEncodeInfo_FrameDropped) ? nil : annexB(output);
            @synchronized(self) {
                if (!frame.bytes || ready.count >= 32) stopped = YES;
                else [ready addObject:frame];
            }
        });
    if (result) { @synchronized(self) { stopped = YES; } }
}
- (void)start:(SCWindow *)source {
    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:source];
    SCStreamConfiguration *config = [SCStreamConfiguration new];
    config.width = 1920;
    config.height = 1080;
    config.showsCursor = NO;
    config.ignoreShadowsSingleWindow = YES;
    config.includeChildWindows = NO;
    config.queueDepth = 8;
    config.minimumFrameInterval = CMTimeMake(1, 120);
    config.pixelFormat = kCVPixelFormatType_32BGRA;
    stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
    if (![stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:queue error:NULL]) {
        @synchronized(self) { stopped = YES; }
        stream = nil;
        return;
    }
    [stream startCaptureWithCompletionHandler:^(NSError *error) {
        if (error) { @synchronized(self) { stopped = YES; } }
    }];
}
@end

void *desktop_bench_open(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        NSRect rect = NSMakeRect(0, 0, 960, 540);
        NSWindow *window = [[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless
                                                       backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed = NO;
        NSRect area = NSScreen.mainScreen.visibleFrame;
        [window setFrameOrigin:NSMakePoint(NSMinX(area), NSMaxY(area)-540)];
        NSRect pixels = [window convertRectToBacking:rect];
        if (pixels.size.width != 1920 || pixels.size.height != 1080) return NULL;
        BenchHost *host = [BenchHost new];
        host->window = window;
        if (![host preparePattern]) return NULL;
        if (VTCompressionSessionCreate(NULL, 1920, 1080, kCMVideoCodecType_H264,
            NULL, NULL, NULL, NULL, NULL, &host->encoder)) return NULL;
        NSDictionary *properties = @{
            (__bridge id)kVTCompressionPropertyKey_ProfileLevel: (__bridge id)kVTProfileLevel_H264_ConstrainedBaseline_AutoLevel,
            (__bridge id)kVTCompressionPropertyKey_RealTime: @YES,
            (__bridge id)kVTCompressionPropertyKey_AllowFrameReordering: @NO,
            (__bridge id)kVTCompressionPropertyKey_ExpectedFrameRate: @60,
            (__bridge id)kVTCompressionPropertyKey_MaxKeyFrameInterval: @1
        };
        if (VTSessionSetProperties(host->encoder, (__bridge CFDictionaryRef)properties) ||
            VTCompressionSessionPrepareToEncodeFrames(host->encoder)) {
            CFRelease(host->encoder);
            return NULL;
        }
        host->ready = [NSMutableArray array];
        host->queue = dispatch_queue_create("streamlyhost.bench", DISPATCH_QUEUE_SERIAL);
        window.title = @"Streamly Source";
        [window orderFrontRegardless];
        [window display];
        if (![host present:0 choice:0]) {
            VTCompressionSessionInvalidate(host->encoder);
            CFRelease(host->encoder);
            [window close];
            return NULL;
        }
        host->link = [window.screen displayLinkWithTarget:host selector:@selector(refresh:)];
        host->activity = [NSProcessInfo.processInfo
            beginActivityWithOptions:NSActivityUserInitiated | NSActivityLatencyCritical
            reason:@"Measure 60 Hz desktop video"];
        [host->link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSDefaultRunLoopMode];
        CGWindowID target = (CGWindowID)window.windowNumber;
        [SCShareableContent getCurrentProcessShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                @synchronized(host) {
                    if (host->stopped) return;
                    for (SCWindow *candidate in content.windows) {
                        if (candidate.windowID == target && candidate.owningApplication.processID == getpid()) {
                            [host start:candidate];
                            return;
                        }
                    }
                    host->stopped = YES;
                }
            });
        }];
        return (__bridge_retained void *)host;
    }
}

int32_t desktop_bench_tick(void *context) {
    @autoreleasepool {
        BenchHost *host = (__bridge BenchHost *)context;
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:nil inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
        @synchronized(host) {
            if (host->stopped || !host->window.visible) return -1;
            if (!host->started || !host->tick) return 0;
            host->tick = NO;
            return 1;
        }
    }
}

uint64_t desktop_bench_draw(void *context, uint64_t marker, uint64_t choice) {
    @autoreleasepool {
        BenchHost *host = (__bridge BenchHost *)context;
        uint64_t source = nowNS();
        if (![host present:(unsigned)marker choice:(unsigned)choice]) {
            @synchronized(host) { host->stopped = YES; }
        }
        return source;
    }
}

int32_t desktop_bench_read(void *context, uint8_t *data, size_t capacity, uint64_t *fields, size_t length) {
    @autoreleasepool {
        BenchHost *host = (__bridge BenchHost *)context;
        @synchronized(host) {
            BenchSample *frame = host->ready.firstObject;
            if (!frame) return 0;
            if (frame.bytes.length > capacity || length != 3) return -1;
            fields[0] = frame.bits & 2047;
            fields[1] = frame.bits >> 11;
            fields[2] = frame.captured;
            memcpy(data, frame.bytes.bytes, frame.bytes.length);
            [host->ready removeObjectAtIndex:0];
            return (int32_t)frame.bytes.length;
        }
    }
}

int32_t desktop_bench_close(void *context) {
    @autoreleasepool {
        BenchHost *host = (__bridge_transfer BenchHost *)context;
        [host->link invalidate];
        [NSProcessInfo.processInfo endActivity:host->activity];
        @synchronized(host) { host->stopped = YES; }
        BOOL ok = YES;
        if (host->stream) {
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            __block BOOL stopped = NO;
            [host->stream stopCaptureWithCompletionHandler:^(NSError *error) {
                stopped = !error;
                dispatch_semaphore_signal(done);
            }];
            ok = !dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)) && stopped;
            if (![host->stream removeStreamOutput:host type:SCStreamOutputTypeScreen error:NULL]) ok = NO;
            host->stream = nil;
        }
        dispatch_sync(host->queue, ^{
            VTCompressionSessionInvalidate(host->encoder);
            CFRelease(host->encoder);
        });
        [host->window close];
        return ok;
    }
}
