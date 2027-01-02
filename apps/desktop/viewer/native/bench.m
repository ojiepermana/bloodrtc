#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>

static uint64_t nowNS(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC); }

// Each row contains one field from the picture. The GPU and window observer
// use separate readbacks and never copy the Host's expected marker.
static int sampleRows(const uint8_t *bits, const uint8_t *band) {
    int code = 0;
    for (int i = 0; i < 16; ++i) {
        uint8_t value = bits[(120*i+60)*4+1];
        if (value >= 200) code |= 1 << i;
        else if (value > 55) return -1;
    }
    int choice = code >> 11;
    if (choice > 18 || (code & 2047) > 1080) return -1;
    for (int i = 0; i < 16; ++i) {
        uint8_t value = band[(120*i+60)*4+1];
        if (!choice ? (value < 75 || value > 180) : choice % 2 ? value > 55 : value < 200) return -1;
    }
    return code;
}

typedef struct { int code; uint64_t at; } WindowSample;

@interface BenchView : NSObject <SCStreamOutput, SCStreamDelegate> {
@public
    NSWindow *window;
    NSView *surface;
    CAMetalLayer *layer;
    id<MTLCommandQueue> commands;
    CVMetalTextureCacheRef cache;
    CMVideoFormatDescriptionRef format;
    VTDecompressionSessionRef decoder;
    NSMutableArray *pictures;
    CADisplayLink *link;
    id activity;
    BOOL tick, stopped, visiblePicture;
    SCStream *stream;
    dispatch_queue_t queue;
    WindowSample samples[64];
    unsigned head, count;
}
@end

@implementation BenchView
- (void)refresh:(CADisplayLink *)sender { tick = YES; }
- (void)stream:(SCStream *)sender didStopWithError:(NSError *)error {
    @synchronized(self) { stopped = YES; }
}
- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    uint64_t at = nowNS();
    NSArray *info = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, false);
    NSNumber *state = info.firstObject[SCStreamFrameInfoStatus];
    if (!state || state.integerValue != SCFrameStatusComplete) return;
    CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
    if (!pixels || CVPixelBufferGetWidth(pixels) != 1920 || CVPixelBufferGetHeight(pixels) != 1080 ||
        CVPixelBufferGetPixelFormatType(pixels) != kCVPixelFormatType_32BGRA ||
        CVPixelBufferLockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly)) {
        @synchronized(self) { stopped = YES; }
        return;
    }
    const uint8_t *base = CVPixelBufferGetBaseAddress(pixels);
    size_t stride = CVPixelBufferGetBytesPerRow(pixels);
    int code = base ? sampleRows(base+540*stride, base+945*stride) : -1;
    CVPixelBufferUnlockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly);
    @synchronized(self) {
        if (stopped || (!visiblePicture && code <= 0)) return;
        if (code < 0 || count >= 64) { stopped = YES; return; }
        visiblePicture = YES;
        samples[(head+count++) % 64] = (WindowSample){code, at};
    }
}
- (void)observe:(SCWindow *)own {
    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:own];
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
        stream = nil;
        stopped = YES;
        return;
    }
    [stream startCaptureWithCompletionHandler:^(NSError *error) {
        if (error) { @synchronized(self) { stopped = YES; } }
    }];
}
- (BOOL)prepare:(const uint8_t *)sps length:(size_t)ns pps:(const uint8_t *)pps length:(size_t)np {
    const uint8_t *sets[] = {sps, pps};
    size_t lengths[] = {ns, np};
    CMVideoFormatDescriptionRef next = NULL;
    if (CMVideoFormatDescriptionCreateFromH264ParameterSets(NULL, 2, sets, lengths, 4, &next)) return NO;
    if (format) {
        BOOL same = CMFormatDescriptionEqual(format, next);
        CFRelease(next);
        return same;
    }
    format = next;
    CMVideoDimensions size = CMVideoFormatDescriptionGetDimensions(next);
    if (size.width != 1920 || size.height != 1080) return NO;
    NSDictionary *attrs = @{
        (__bridge id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
        (__bridge id)kCVPixelBufferMetalCompatibilityKey: @YES,
        (__bridge id)kCVPixelBufferIOSurfacePropertiesKey: @{}
    };
    return !VTDecompressionSessionCreate(NULL, format, NULL, (__bridge CFDictionaryRef)attrs, NULL, &decoder)
        && !VTSessionSetProperty(decoder, kVTDecompressionPropertyKey_RealTime, kCFBooleanTrue);
}
- (void)dispose {
    [link invalidate];
    [NSProcessInfo.processInfo endActivity:activity];
    [surface removeFromSuperview];
    if (decoder) {
        VTDecompressionSessionInvalidate(decoder);
        CFRelease(decoder);
    }
    if (format) CFRelease(format);
    if (cache) CFRelease(cache);
}
@end

void *viewer_bench_open(uint8_t control) {
    @autoreleasepool {
        for (NSWindow *window in NSApp.windows) {
            if (!window.visible || ![window.title isEqualToString:@"Streamly Benchmark"]) continue;
            NSRect area = NSScreen.mainScreen.visibleFrame;
            [window setFrameOrigin:NSMakePoint(NSMaxX(area)-960, NSMinY(area))];
            NSRect bounds = window.contentView.bounds;
            NSRect pixels = [window.contentView convertRectToBacking:bounds];
            if (pixels.size.width != 1920 || pixels.size.height != 1080 ||
                !NSEqualSizes(window.frame.size, bounds.size)) return NULL;
            BenchView *view = [BenchView new];
            view->window = window;
            view->pictures = [NSMutableArray array];
            id<MTLDevice> device = MTLCreateSystemDefaultDevice();
            view->commands = [device newCommandQueue];
            if (!view->commands || CVMetalTextureCacheCreate(NULL, NULL, device, NULL, &view->cache)) return NULL;
            view->surface = [[NSView alloc] initWithFrame:bounds];
            view->layer = [CAMetalLayer layer];
            view->layer.device = device;
            view->layer.framebufferOnly = NO;
            view->layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
            view->layer.contentsScale = window.backingScaleFactor;
            view->layer.drawableSize = pixels.size;
            view->surface.layer = view->layer;
            view->surface.wantsLayer = YES;
            [window.contentView addSubview:view->surface];
            view->link = [window.screen displayLinkWithTarget:view selector:@selector(refresh:)];
            view->activity = [NSProcessInfo.processInfo
                beginActivityWithOptions:NSActivityUserInitiated | NSActivityLatencyCritical
                reason:@"Measure 60 Hz desktop video"];
            [view->link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSDefaultRunLoopMode];
            if (!control) {
                view->queue = dispatch_queue_create("streamlyviewer.bench", DISPATCH_QUEUE_SERIAL);
                CGWindowID target = (CGWindowID)window.windowNumber;
                [SCShareableContent getCurrentProcessShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
                    @synchronized(view) {
                        if (view->stopped) return;
                        for (SCWindow *candidate in content.windows) {
                            if (candidate.windowID == target && candidate.owningApplication.processID == getpid()) {
                                [view observe:candidate];
                                return;
                            }
                        }
                        view->stopped = YES;
                    }
                }];
            }
            return (__bridge_retained void *)view;
        }
        return NULL;
    }
}

int32_t viewer_bench_tick(void *context) {
    @autoreleasepool {
        BenchView *view = (__bridge BenchView *)context;
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:nil inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
        @synchronized(view) {
            if (view->stopped || !view->window.visible) return -1;
            if (!view->tick) return 0;
            view->tick = NO;
            return 1;
        }
    }
}

// Reuse a single decoder for this fixed format. Every sample is independent.
// No temporal or asynchronous flags, so the output handler runs before return.
int32_t viewer_bench_submit(void *context, const uint8_t *sps, size_t ns, const uint8_t *pps, size_t np,
                            const uint8_t *slices, size_t length) {
    @autoreleasepool {
        BenchView *view = (__bridge BenchView *)context;
        if (ns < 4 || ns > 4096 || np < 2 || np > 4096 || length > 262144 || length < 6 ||
            sps[1] != 0x42 || !(sps[2] & 0x40) || sps[3] != 42 || view->pictures.count >= 32 ||
            ![view prepare:sps length:ns pps:pps length:np]) return 0;
        NSMutableData *bytes = [NSMutableData dataWithBytes:slices length:length];
        uint8_t *p = bytes.mutableBytes;
        for (size_t at = 0; at < length;) {
            if (length-at < 6 || memcmp(p+at, "\0\0\0\1", 4) || (p[at+4] & 31) != 5) return 0;
            size_t end = at+5;
            while (end+4 <= length && memcmp(p+end, "\0\0\0\1", 4)) ++end;
            if (end+4 > length) end = length;
            uint32_t size = CFSwapInt32HostToBig((uint32_t)(end-at-4));
            memcpy(p+at, &size, 4);
            at = end;
        }
        CMBlockBufferRef block = NULL;
        CMSampleBufferRef sample = NULL;
        if (CMBlockBufferCreateWithMemoryBlock(NULL, p, length, kCFAllocatorNull, NULL, 0, length, 0, &block)) return 0;
        OSStatus status = CMSampleBufferCreateReady(NULL, block, view->format, 1, 0, NULL, 1, &length, &sample);
        CFRelease(block);
        if (status) return 0;
        __block BOOL decoded = NO;
        status = VTDecompressionSessionDecodeFrameWithOutputHandler(view->decoder, sample, 0, NULL,
            ^(OSStatus err, VTDecodeInfoFlags flags, CVImageBufferRef image, CMTime pts, CMTime duration) {
                if (err || (flags & kVTDecodeInfo_FrameDropped) || !image ||
                    CVPixelBufferGetWidth(image) != 1920 || CVPixelBufferGetHeight(image) != 1080 ||
                    CVPixelBufferGetPixelFormatType(image) != kCVPixelFormatType_32BGRA) return;
                [view->pictures addObject:(__bridge id)image];
                decoded = YES;
            });
        CFRelease(sample);
        return !status && decoded;
    }
}

int32_t viewer_bench_present(void *context, uint64_t *sample, size_t length) {
    @autoreleasepool {
        BenchView *view = (__bridge BenchView *)context;
        CVPixelBufferRef pixels = (__bridge CVPixelBufferRef)view->pictures.firstObject;
        CVMetalTextureRef source = NULL;
        if (!pixels || length != 4 || CVMetalTextureCacheCreateTextureFromImage(NULL, view->cache, pixels,
            NULL, MTLPixelFormatBGRA8Unorm, 1920, 1080, 0, &source)) return 0;
        id<CAMetalDrawable> drawable = [view->layer nextDrawable];
        id<MTLCommandBuffer> command = [view->commands commandBuffer];
        id<MTLTexture> texture = drawable.texture;
        if (!command || !texture || texture.width != 1920 || texture.height != 1080) {
            CFRelease(source);
            return 0;
        }
        const size_t stride = 1920*4;
        id<MTLBuffer> rows = [view->layer.device newBufferWithLength:2*stride options:MTLResourceStorageModeShared];
        id<MTLBlitCommandEncoder> blit = [command blitCommandEncoder];
        if (!blit || !rows) { CFRelease(source); return 0; }
        [blit copyFromTexture:CVMetalTextureGetTexture(source) toTexture:texture];
        for (int i = 0; i < 2; ++i)
            [blit copyFromTexture:texture sourceSlice:0 sourceLevel:0
                sourceOrigin:MTLOriginMake(0, i ? 945 : 540, 0) sourceSize:MTLSizeMake(1920, 1, 1)
                toBuffer:rows destinationOffset:i*stride destinationBytesPerRow:stride destinationBytesPerImage:stride];
        [blit endEncoding];
        __block uint64_t done = 0;
        [command addCompletedHandler:^(id<MTLCommandBuffer> buffer) { done = nowNS(); }];
        [command presentDrawable:drawable atTime:view->link.targetTimestamp];
        [command commit];
        [command waitUntilCompleted];
        CFRelease(source);
        [view->pictures removeObjectAtIndex:0];
        if (command.status != MTLCommandBufferStatusCompleted || !done ||
            command.GPUEndTime <= command.GPUStartTime) return 0;
        const uint8_t *bits = rows.contents;
        int code = sampleRows(bits, bits+stride);
        if (code < 0) return 0;
        sample[0] = code & 2047;
        sample[1] = code >> 11;
        sample[2] = done;
        sample[3] = (uint64_t)((command.GPUEndTime-command.GPUStartTime)*1e9);
        return 1;
    }
}

int32_t viewer_bench_read(void *context, uint64_t *sample, size_t length) {
    BenchView *view = (__bridge BenchView *)context;
    @synchronized(view) {
        if (length != 4 || !view->count) return 0;
        WindowSample next = view->samples[view->head++ % 64];
        --view->count;
        sample[0] = next.code & 2047;
        sample[1] = next.code >> 11;
        sample[2] = next.at;
        return 1;
    }
}

int32_t viewer_bench_close(void *context) {
    @autoreleasepool {
        BenchView *view = (__bridge_transfer BenchView *)context;
        BOOL ok;
        @synchronized(view) {
            ok = !view->stopped;
            view->stopped = YES;
        }
        if (view->stream) {
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            __block BOOL stopped = NO;
            [view->stream stopCaptureWithCompletionHandler:^(NSError *error) {
                stopped = !error;
                dispatch_semaphore_signal(done);
            }];
            if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)) || !stopped) ok = NO;
            if (![view->stream removeStreamOutput:view type:SCStreamOutputTypeScreen error:NULL]) ok = NO;
            view->stream = nil;
        }
        [view dispose];
        return ok;
    }
}
