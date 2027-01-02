#import <AppKit/AppKit.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>

// Only the AppKit window owns the selected digits. No graphics are drawn
// into the encoder's input. The bottom cell alternates between two columns.
@interface HostPattern : NSView
@property unsigned number;
@property BOOL right;
@end

@implementation HostPattern
- (void)drawRect:(NSRect)dirty {
    const char *rows[] = {"75557", "75557"};
    if (self.number == 17) { rows[0] = "26227"; rows[1] = "71222"; }
    if (self.number == 42) { rows[0] = "55711"; rows[1] = "71747"; }
    NSColor *background = self.number ? [NSColor colorWithSRGBRed:.05 green:.39 blue:.27 alpha:1]
                                      : [NSColor colorWithSRGBRed:.04 green:.18 blue:.68 alpha:1];
    [background setFill];
    NSRectFill(self.bounds);
    [NSColor.whiteColor setFill];
    for (int i = 0; i < 2; ++i) {
        for (int y = 0; y < 5; ++y)
            for (int x = 0; x < 3; ++x)
                if ((rows[i][y] - '0') & (4 >> x))
                    NSRectFill(NSMakeRect((2 + 4*i + x)*30, (6-y)*30, 30, 30));
    }
    NSRectFill(NSMakeRect(self.right ? 270 : 60, 30, 30, 30));
}
@end

// Copy only SPS, PPS and one IDR, discarding codec metadata such as SEI.
static NSData *accessUnit(CMSampleBufferRef sample) {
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
        [data appendBytes:prefix length:4];
        [data appendBytes:bytes length:size];
    }
    size_t total = CMBlockBufferGetDataLength(block);
    if (total > 65536) return nil;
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
            if (found || data.length + 4 + size > 65536) return nil;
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

@interface HostCapture : NSObject <SCStreamOutput, SCStreamDelegate> {
@public
    NSWindow *window;
    HostPattern *pattern;
    SCStream *stream;
    BOOL attached;
    VTCompressionSessionRef encoder;
    dispatch_queue_t queue;
    NSData *latest;
    BOOL busy, stopped, streamEnded;
    int64_t tick;
    BOOL measuring;
    uint64_t captures, latestID, latestNS;
    CFTimeInterval next;
}
@end

@implementation HostCapture
- (void)stream:(SCStream *)sender didStopWithError:(NSError *)error {
    @synchronized(self) {
        stopped = YES;
        streamEnded = YES;
    }
}
- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
    NSArray *info = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample, false);
    NSNumber *state = info.firstObject[SCStreamFrameInfoStatus];
    if (!pixels || !state || state.integerValue != SCFrameStatusComplete ||
        CVPixelBufferGetWidth(pixels) != 120 || CVPixelBufferGetHeight(pixels) != 80) return;
    uint64_t received = measuring ? clock_gettime_nsec_np(CLOCK_MONOTONIC) : 0;
    uint64_t captureID = 0;
    @synchronized(self) {
        if (measuring) captureID = ++captures;
        if (stopped || busy) return;
        busy = YES;
    }
    NSDictionary *options = @{(__bridge id)kVTEncodeFrameOptionKey_ForceKeyFrame: @YES};
    OSStatus result = VTCompressionSessionEncodeFrameWithOutputHandler(encoder, pixels,
        CMTimeMake(++tick, 10), CMTimeMake(1, 10), (__bridge CFDictionaryRef)options, NULL,
        ^(OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef output) {
            NSData *frame = status || !output ? nil : accessUnit(output);
            @synchronized(self) {
                busy = NO;
                if (!stopped && !(flags & kVTEncodeInfo_FrameDropped)) {
                    if (frame) {
                        latest = frame;
                        // The encoder callback owns this sample's identity,
                        // even if another sample arrived while it was busy.
                        latestID = captureID;
                        latestNS = received;
                    }
                    else stopped = YES;
                }
            }
        });
    if (result) { @synchronized(self) { stopped = YES; } }
}

- (void)start:(SCWindow *)source {
    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:source];
    SCStreamConfiguration *config = [SCStreamConfiguration new];
    config.width = 120;
    config.height = 80;
    config.showsCursor = NO;
    config.ignoreShadowsSingleWindow = YES;
    config.includeChildWindows = NO;
    config.queueDepth = 3;
    config.minimumFrameInterval = CMTimeMake(1, 10);
    config.pixelFormat = kCVPixelFormatType_32BGRA;
    stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
    if (![stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:queue error:NULL]) {
        stopped = YES;
        return;
    }
    attached = YES;
    [stream startCaptureWithCompletionHandler:^(NSError *error) {
        if (error) { @synchronized(self) { stopped = YES; } }
    }];
}
@end

// Blood drives AppKit from its main polling loop. Asynchronous discovery
// returns to that same thread before checking the original window identity.
void *desktop_open(uint8_t denied, uint8_t measure) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        HostCapture *host = [HostCapture new];
        host->measuring = measure != 0;
        if (VTCompressionSessionCreate(NULL, 120, 80, kCMVideoCodecType_H264,
            NULL, NULL, NULL, NULL, NULL, &host->encoder)) return NULL;
        NSDictionary *properties = @{
            (__bridge id)kVTCompressionPropertyKey_ProfileLevel: (__bridge id)kVTProfileLevel_H264_Baseline_3_1,
            (__bridge id)kVTCompressionPropertyKey_RealTime: @YES,
            (__bridge id)kVTCompressionPropertyKey_AllowFrameReordering: @NO,
            (__bridge id)kVTCompressionPropertyKey_MaxKeyFrameInterval: @1
        };
        if (VTSessionSetProperties(host->encoder, (__bridge CFDictionaryRef)properties)) {
            CFRelease(host->encoder);
            return NULL;
        }
        host->queue = dispatch_queue_create("streamlyhost.capture", DISPATCH_QUEUE_SERIAL);
        NSRect rect = NSMakeRect(0, 0, 360, 240);
        NSWindow *window = [[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless
                                                       backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed = NO;
        window.title = @"Streamly Host";
        [window center];
        [window setFrameOrigin:NSMakePoint(MAX(NSMinX(window.screen.visibleFrame), window.frame.origin.x-400),
                                           window.frame.origin.y)];
        host->pattern = [[HostPattern alloc] initWithFrame:rect];
        window.contentView = host->pattern;
        host->window = window;
        [window orderFrontRegardless];
        [window display];
        CGWindowID target = (CGWindowID)window.windowNumber;
        void (^discover)(SCShareableContent *, NSError *) = ^(SCShareableContent *content, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (host->stopped || !window.visible) return;
                if (error || !content) {
                    host->stopped = YES;
                    return;
                }
                for (SCWindow *candidate in content.windows) {
                    if (candidate.windowID == target && candidate.owningApplication.processID == getpid()) {
                        [host start:candidate];
                        return;
                    }
                }
                host->stopped = YES;
            });
        };
        if (denied) discover(nil, [NSError errorWithDomain:SCStreamErrorDomain code:SCStreamErrorUserDeclined userInfo:nil]);
        else [SCShareableContent getCurrentProcessShareableContentWithCompletionHandler:discover];
        return (__bridge_retained void *)host;
    }
}

int32_t desktop_read(void *context, uint8_t *bytes, size_t capacity, uint64_t *sample, size_t fields) {
    @autoreleasepool {
        HostCapture *host = (__bridge HostCapture *)context;
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:nil
                                              inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
        CFTimeInterval now = CFAbsoluteTimeGetCurrent();
        if (now >= host->next) {
            host->pattern.right = !host->pattern.right;
            host->pattern.needsDisplay = YES;
            host->next = now + .2;
        }
        [NSApp updateWindows];
        @synchronized(host) {
            if (host->stopped || !host->window.visible) return -1;
            if (host->latest.length > capacity) return -1;
            int32_t size = (int32_t)host->latest.length;
            if (size && fields == 2) {
                sample[0] = host->latestID;
                sample[1] = host->latestNS;
            }
            if (size) memcpy(bytes, host->latest.bytes, size);
            host->latest = nil;
            return size;
        }
    }
}

void desktop_select(void *context, uint8_t number) {
    @autoreleasepool {
        HostCapture *host = (__bridge HostCapture *)context;
        host->pattern.number = number;
        host->pattern.needsDisplay = YES;
        [host->window display];
    }
}

void desktop_close_window(void *context) {
    @autoreleasepool {
        HostCapture *host = (__bridge HostCapture *)context;
        [host->window close];
    }
}

int32_t desktop_release(void *context, uint8_t simulateStopError, uint64_t *captures) {
    @autoreleasepool {
        HostCapture *host = (__bridge_transfer HostCapture *)context;
        BOOL alreadyEnded;
        @synchronized(host) {
            alreadyEnded = host->streamEnded;
            host->stopped = YES;
            *captures = host->captures;
            host->latest = nil;
        }
        BOOL ok = YES;
        // A delegate stop ends capture. An encoder failure only stops admission.
        if (host->attached && !alreadyEnded) {
            dispatch_semaphore_t stopped = dispatch_semaphore_create(0);
            __block BOOL stopOK = NO;
            [host->stream stopCaptureWithCompletionHandler:^(NSError *error) {
                if (simulateStopError)
                    error = [NSError errorWithDomain:SCStreamErrorDomain code:SCStreamErrorInternalError userInfo:nil];
                stopOK = !error;
                dispatch_semaphore_signal(stopped);
            }];
            // A late callback retains its own result. Only read it after a signal.
            ok = !dispatch_semaphore_wait(stopped, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)) && stopOK;
        }
        if (host->attached && ![host->stream removeStreamOutput:host type:SCStreamOutputTypeScreen error:NULL]) ok = NO;
        host->stream = nil;
        dispatch_sync(host->queue, ^{
            VTCompressionSessionInvalidate(host->encoder);
            CFRelease(host->encoder);
        });
        if (host->window.visible) [host->window close];
        return ok;
    }
}
