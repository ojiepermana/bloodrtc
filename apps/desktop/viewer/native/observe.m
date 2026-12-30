#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>

// Sample only the local Viewer window. Images never leave this callback.
// The UI supplies the video rectangle in content points, top left origin.
@interface ViewerObserver : NSObject <SCStreamOutput> {
@public
    SCStream *stream;
    dispatch_queue_t queue;
    CGRect grid;
    CGSize content;
    CGSize windowSize;
    uint8_t cells[12 * 8 * 4];
    uint64_t observed;
    BOOL stopped;
}
@end

@implementation ViewerObserver
- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    uint64_t now = clock_gettime_nsec_np(CLOCK_MONOTONIC);
    NSArray *metadata = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, false);
    NSNumber *state = metadata.firstObject[SCStreamFrameInfoStatus];
    CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
    if (!pixels || !state || state.integerValue != SCFrameStatusComplete ||
        CVPixelBufferGetPixelFormatType(pixels) != kCVPixelFormatType_32BGRA ||
        CVPixelBufferLockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly)) return;
    @synchronized(self) {
        size_t width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels);
        const uint8_t *base = CVPixelBufferGetBaseAddress(pixels);
        // Include the title bar above the content. Stretch the entire
        // window to its size in points so the scale is independent of DPI.
        if (!stopped && base && grid.size.width > 0 && grid.size.height > 0 &&
            CGRectContainsRect(CGRectMake(0, 0, content.width, content.height), grid) &&
            width == content.width && height >= content.height) {
            for (int y = 0; y < 8; ++y) {
                size_t py = height - content.height + grid.origin.y + (y + .5) * grid.size.height / 8;
                for (int x = 0; x < 12; ++x) {
                    size_t px = grid.origin.x + (x + .5) * grid.size.width / 12;
                    memcpy(&cells[4 * (12*y+x)], base + py * CVPixelBufferGetBytesPerRow(pixels) + 4 * px, 4);
                }
            }
            observed = now;
        }
    }
    CVPixelBufferUnlockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly);
}

- (void)start:(SCWindow *)window {
    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:window];
    SCStreamConfiguration *config = [SCStreamConfiguration new];
    config.width = windowSize.width;
    config.height = windowSize.height;
    config.showsCursor = NO;
    config.ignoreShadowsSingleWindow = YES;
    config.includeChildWindows = NO;
    config.queueDepth = 3;
    config.minimumFrameInterval = CMTimeMake(1, 60);
    config.pixelFormat = kCVPixelFormatType_32BGRA;
    stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:nil];
    if (![stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:queue error:NULL]) {
        stream = nil;
        return;
    }
    [stream startCaptureWithCompletionHandler:^(NSError *error) {}];
}
@end

void *viewer_observe(void) {
    @autoreleasepool {
        for (NSWindow *window in NSApp.windows) {
            if (!window.visible || ![window.title isEqualToString:@"BloodRTC Viewer"]) continue;
            ViewerObserver *observer = [ViewerObserver new];
            observer->queue = dispatch_queue_create("rtcviewer.observe", DISPATCH_QUEUE_SERIAL);
            observer->content = window.contentView.bounds.size;
            observer->windowSize = window.frame.size;
            CGWindowID target = (CGWindowID)window.windowNumber;
            [SCShareableContent getCurrentProcessShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
                @synchronized(observer) {
                    if (error || observer->stopped) return;
                    for (SCWindow *candidate in content.windows) {
                        if (candidate.windowID == target && candidate.owningApplication.processID == getpid()) {
                            [observer start:candidate];
                            return;
                        }
                    }
                }
            }];
            return (__bridge_retained void *)observer;
        }
        return NULL;
    }
}

uint64_t viewer_sample(void *context, float x, float y, float w, float h, uint8_t *bytes, size_t length) {
    ViewerObserver *observer = (__bridge ViewerObserver *)context;
    if (!observer || length != sizeof observer->cells) return 0;
    @synchronized(observer) {
        CGRect grid = CGRectMake(x, y, w, h);
        if (!CGRectEqualToRect(grid, observer->grid)) {
            observer->grid = grid;
            observer->observed = 0;
        }
        memcpy(bytes, observer->cells, length);
        return observer->observed;
    }
}

void viewer_stop_observing(void *context) {
    @autoreleasepool {
        ViewerObserver *observer = (__bridge_transfer ViewerObserver *)context;
        if (!observer) return;
        @synchronized(observer) { observer->stopped = YES; }
        [observer->stream stopCaptureWithCompletionHandler:^(NSError *error) {}];
        [observer->stream removeStreamOutput:observer type:SCStreamOutputTypeScreen error:NULL];
        observer->stream = nil;
    }
}
