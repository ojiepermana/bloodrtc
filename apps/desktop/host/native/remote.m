#import <AppKit/AppKit.h>
#import "../../clipboard.h"
#import "finder.h"
#define BLOOD_FINDER_HOST 1
#import "../../file_drop.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>
#import "remote_input.h"
#import "sound.h"
#import "virtual_display.h"
#include <arpa/inet.h>

// The UI thread takes the newest complete display frame. Only one encoded
// picture can be pending, so a delta frame never overtakes its reference.
@interface DisplaySession : NSObject <SCStreamOutput, SCStreamDelegate> {
@public
    SCStream *stream;
    SCStreamConfiguration *config;
    RTCVirtualDisplay *virtualDisplay;
    CGSize requested;
    uint64_t resizeAfter;
    BOOL starting, resizing, started, controlEnabled;
    VTCompressionSessionRef encoder;
    CVPixelBufferRef pixels;
    NSData *packet;
    BOOL busy, fresh, stopped, key, force;
    size_t width, height;
    CGDirectDisplayID display;
    CGRect bounds;
    uint64_t nextNs, last;
    RemoteInput *input;
    SystemSound *sound;
    uint8_t fps, mbps;
}
@end

static NSData *picture(CMSampleBufferRef sample, BOOL *sync) {
    CMBlockBufferRef block = CMSampleBufferGetDataBuffer(sample);
    CMFormatDescriptionRef format = CMSampleBufferGetFormatDescription(sample);
    if (!block || !format) return nil;
    size_t count = CMBlockBufferGetDataLength(block);
    if (!count || count > 2000000) return nil;
    const uint8_t start[] = {0,0,0,1};
    NSMutableData *out = [NSMutableData data];
    for (size_t pos = 0; pos < count;) {
        uint32_t length;
        uint8_t type;
        if (count-pos < 5 || CMBlockBufferCopyDataBytes(block,pos,4,&length) ||
            CMBlockBufferCopyDataBytes(block,pos+4,1,&type)) return nil;
        pos += 4;
        length = ntohl(length);
        if (!length || length > count-pos) return nil;
        type &= 31;
        if (type == 5 && !*sync) {
            for (int i=0; i<2; i++) {
                const uint8_t *bytes;
                size_t size;
                int prefix;
                if (CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format,i,&bytes,&size,NULL,&prefix)
                    || prefix != 4 || !size || size > 4096) return nil;
                [out appendBytes:start length:4];
                [out appendBytes:bytes length:size];
            }
            *sync = YES;
        }
        if (type == 1 || type == 5) {
            [out appendBytes:start length:4];
            size_t offset = out.length;
            out.length += length;
            if (CMBlockBufferCopyDataBytes(block,pos,length,(uint8_t *)out.mutableBytes+offset)) return nil;
        }
        pos += length;
    }
    return out.length ? out : nil;
}

@implementation DisplaySession
- (void)stop:(NSNotification *)note {
    @synchronized(self) { stopped = YES; }
}
- (void)stream:(SCStream *)sender didStopWithError:(NSError *)error { [self stop:nil]; }
- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    if (type == SCStreamOutputTypeAudio) {
        @autoreleasepool { [sound capture:sample]; }
        return;
    }
    NSArray *attachments = (__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample,false);
    NSNumber *state = attachments.firstObject[SCStreamFrameInfoStatus];
    if (!state) return;
    if (state.integerValue == SCFrameStatusStopped) { [self stop:nil]; return; }
    if (state.integerValue != SCFrameStatusComplete) return;
    CVPixelBufferRef buffer = CMSampleBufferGetImageBuffer(sample);
    @synchronized(self) {
        if (!buffer || CVPixelBufferGetWidth(buffer)!=width || CVPixelBufferGetHeight(buffer)!=height) return;
        if (stopped) return;
        if (pixels) CVPixelBufferRelease(pixels);
        pixels = CVPixelBufferRetain(buffer);
        fresh = YES;
    }
}
- (void)start {
    [SCShareableContent getShareableContentExcludingDesktopWindows:NO onScreenWindowsOnly:YES
        completionHandler:^(SCShareableContent *content, NSError *error) {
        SCDisplay *source = nil;
        for (SCDisplay *d in content.displays) if (d.displayID == self->display) source = d;
        @synchronized(self) {
            if (self->stopped) return;
            if (!source || error) {
                // WindowServer can publish bounds before ScreenCaptureKit
                // sees a newly attached display. The session deadline bounds retries.
                if (self->virtualDisplay && !error) {
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),
                        dispatch_get_main_queue(), ^{
                            @synchronized(self) { if (!self->stopped) [self start]; }
                        });
                } else self->stopped = YES;
                return;
            }
            SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:source excludingWindows:@[]];
            SCStreamConfiguration *cfg = [SCStreamConfiguration new];
            cfg.width = self->width;
            cfg.height = self->height;
            // Keep the source ready for live rate changes. The encoder takes
            // only the newest frame at the selected cadence.
            cfg.minimumFrameInterval = CMTimeMake(1,120);
            if (self->sound) {
                cfg.capturesAudio = YES;
                cfg.excludesCurrentProcessAudio = YES;
                cfg.sampleRate = 48000;
                cfg.channelCount = 2;
            }
            cfg.showsCursor = YES;
            cfg.queueDepth = 5;
            cfg.pixelFormat = kCVPixelFormatType_32BGRA;
            self->config = cfg;
            self->stream = [[SCStream alloc] initWithFilter:filter configuration:cfg delegate:self];
            if (![self->stream addStreamOutput:self type:SCStreamOutputTypeScreen
                sampleHandlerQueue:dispatch_queue_create("rtc.display",DISPATCH_QUEUE_SERIAL) error:NULL]) {
                self->stopped = YES;
                return;
            }
            if (self->sound && ![self->stream addStreamOutput:self type:SCStreamOutputTypeAudio
                sampleHandlerQueue:dispatch_queue_create("rtc.sound",DISPATCH_QUEUE_SERIAL) error:NULL]) {
                self->stopped = YES;
                return;
            }
            [self->stream startCaptureWithCompletionHandler:^(NSError *failure) {
                @synchronized(self) {
                    if (failure) self->stopped = YES;
                    else self->started = YES;
                }
            }];
        }
    }];
}
- (void)encode:(CVPixelBufferRef)buffer time:(uint64_t)ms keyframe:(BOOL)idr {
    NSDictionary *options = idr ? @{(__bridge id)kVTEncodeFrameOptionKey_ForceKeyFrame:@YES} : nil;
    OSStatus result = VTCompressionSessionEncodeFrameWithOutputHandler(encoder,buffer,CMTimeMake(ms,1000),
        kCMTimeInvalid,(__bridge CFDictionaryRef)options,NULL,
        ^(OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef output) {
            @autoreleasepool {
                BOOL sync = NO;
                NSData *bytes = status || !output ? nil : picture(output,&sync);
                @synchronized(self) {
                    self->busy = NO;
                    if (status) self->stopped = YES;
                    if (!bytes) self->force = YES;
                    self->packet = bytes;
                    self->key = sync;
                }
            }
        });
    if (result) [self stop:nil];
}
@end

// Called only in response to the local user's explicit approval.
int32_t desktop_remote_access(uint8_t control) {
    if (!CGPreflightScreenCaptureAccess() && !CGRequestScreenCaptureAccess()) return 0;
    return control && (CGPreflightPostEventAccess() || CGRequestPostEventAccess()) ? 2 : 1;
}

static BOOL prepareEncoder(DisplaySession *d) {
    if (VTCompressionSessionCreate(NULL,(int32_t)d->width,(int32_t)d->height,kCMVideoCodecType_H264,
        NULL,NULL,NULL,NULL,NULL,&d->encoder)) return NO;
    NSDictionary *settings = @{
        (__bridge id)kVTCompressionPropertyKey_RealTime:@YES,
        (__bridge id)kVTCompressionPropertyKey_AllowFrameReordering:@NO,
        (__bridge id)kVTCompressionPropertyKey_ProfileLevel:(__bridge id)kVTProfileLevel_H264_Baseline_AutoLevel,
        (__bridge id)kVTCompressionPropertyKey_AverageBitRate:@(d->mbps * 1000000),
        (__bridge id)kVTCompressionPropertyKey_ExpectedFrameRate:@(d->fps),
        (__bridge id)kVTCompressionPropertyKey_MaxKeyFrameInterval:@60
    };
    if (VTSessionSetProperties(d->encoder,(__bridge CFDictionaryRef)settings)) {
        VTCompressionSessionInvalidate(d->encoder);
        CFRelease(d->encoder);
        return NO;
    }
    return YES;
}

void *desktop_remote_open(uint8_t control, uint8_t audio, uint8_t useVirtual) {
    @autoreleasepool {
        if (!CGPreflightScreenCaptureAccess() || (control && !CGPreflightPostEventAccess())) return NULL;
        // An unattended reconnect must not start a new capture behind
        // the lock screen or in an inactive user session.
        NSDictionary *console = CFBridgingRelease(CGSessionCopyCurrentDictionary());
        if (![console[(__bridge NSString *)kCGSessionOnConsoleKey] boolValue] ||
            [console[@"CGSSessionScreenIsLocked"] boolValue]) return NULL;
        DisplaySession *d = [DisplaySession new];
        if (audio) {
            d->sound = [SystemSound new];
            if (!d->sound) return NULL;
        }
        d->fps = 30;
        d->mbps = 20;
        d->controlEnabled = control;
        if (useVirtual) {
            d->virtualDisplay = createVirtualDisplay();
            d->requested = CGSizeMake(1440,900);
            if (!d->virtualDisplay || !applyRetinaSize(d->virtualDisplay,d->requested)) return NULL;
            d->display = d->virtualDisplay.displayID;
            if (!d->display) return NULL;
            d->width = 2*d->requested.width;
            d->height = 2*d->requested.height;
        } else {
            d->display = CGMainDisplayID();
            CGDisplayModeRef mode = CGDisplayCopyDisplayMode(d->display);
            if (!mode) return NULL;
            double w = CGDisplayModeGetPixelWidth(mode), h = CGDisplayModeGetPixelHeight(mode);
            CGDisplayModeRelease(mode);
            if (!w || !h) return NULL;
            double ratio = MIN(1.0,MIN(3840.0/MAX(w,h),2160.0/MIN(w,h)));
            d->width = 2*lround(w*ratio/2);
            d->height = 2*lround(h*ratio/2);
        }
        d->bounds = CGDisplayBounds(d->display);
        finderDisplay = d->display;
        if (!useVirtual && CGRectIsEmpty(d->bounds)) return NULL;
        if (!prepareEncoder(d)) return NULL;
        if (control && !useVirtual) d->input = [[RemoteInput alloc] initWithBounds:d->bounds];
        d->force = YES;
        NSNotificationCenter *nc = NSWorkspace.sharedWorkspace.notificationCenter;
        for (NSString *name in @[NSWorkspaceSessionDidResignActiveNotification,NSWorkspaceScreensDidSleepNotification,NSWorkspaceWillSleepNotification])
            [nc addObserver:d selector:@selector(stop:) name:name object:nil];
        [NSDistributedNotificationCenter.defaultCenter addObserver:d selector:@selector(stop:)
            name:@"com.apple.screenIsLocked" object:nil];
        if (!useVirtual) [d start];
        return (__bridge_retained void *)d;
    }
}

uint8_t desktop_remote_video(void *ptr, uint8_t fps, uint8_t mbps) {
    @autoreleasepool {
        DisplaySession *d = (__bridge DisplaySession *)ptr;
        if (fps < 30 || fps > 120 || !mbps || mbps > 100) return 0;
        if (fps != d->fps) {
            if (VTSessionSetProperty(d->encoder,kVTCompressionPropertyKey_ExpectedFrameRate,
                (__bridge CFNumberRef)@(fps))) return 0;
            d->nextNs = 0;
        }
        if (mbps != d->mbps && VTSessionSetProperty(d->encoder,kVTCompressionPropertyKey_AverageBitRate,
            (__bridge CFNumberRef)@(mbps * 1000000))) return 0;
        d->mbps = mbps;
        d->fps = fps;
        return 1;
    }
}

int32_t desktop_remote_audio(void *ptr, uint8_t *bytes, size_t capacity) {
    @autoreleasepool {
        DisplaySession *d = (__bridge DisplaySession *)ptr;
        return [d->sound read:bytes capacity:capacity];
    }
}

void desktop_remote_size(void *ptr, uint32_t width, uint32_t height) {
    DisplaySession *d = (__bridge DisplaySession *)ptr;
    CGSize size = viewerPoints(width,height);
    if (d->virtualDisplay && !CGSizeEqualToSize(size,CGSizeZero)) d->requested = size;
}

// Run on the panel thread between frames. No encoder callback may be
// outstanding when changing dimensions. Keep the same display and audio.
static BOOL resizeDisplay(DisplaySession *d, uint64_t now) {
    CGSize size = d->requested;
    if (!applyRetinaSize(d->virtualDisplay,size)) return NO;
    [d->input releaseAll];
    d->input = nil;
    d->resizing = YES;
    d->resizeAfter = now + 1000;
    d->packet = nil;
    if (d->pixels) CVPixelBufferRelease(d->pixels);
    d->pixels = NULL;
    VTCompressionSessionInvalidate(d->encoder);
    CFRelease(d->encoder);
    d->encoder = NULL;
    d->width = 2*size.width;
    d->height = 2*size.height;
    if (!prepareEncoder(d)) { d->encoder = NULL; return NO; }
    d->config.width = d->width;
    d->config.height = d->height;
    [d->stream updateConfiguration:d->config completionHandler:^(NSError *error) {
        @synchronized(d) {
            if (error) d->stopped = YES;
            d->resizing = NO;
            d->force = YES;
        }
    }];
    return YES;
}

int32_t desktop_remote_read(void *ptr, uint8_t *dst, size_t capacity, uint8_t refresh) {
    @autoreleasepool {
        DisplaySession *d = (__bridge DisplaySession *)ptr;
        uint64_t nowNs = clock_gettime_nsec_np(CLOCK_MONOTONIC);
        uint64_t now = nowNs/1000000;
        CVPixelBufferRef buffer = NULL;
        BOOL idr = NO;
        @synchronized(d) {
            if (d->stopped) return -1;
            CGRect current = CGDisplayBounds(d->display);
            if (d->virtualDisplay) {
                if (CGDisplayIsInMirrorSet(d->display)) return -1;
                if (d->resizing) return 0;
                CGSize points = CGSizeMake(d->width/2,d->height/2);
                if (!CGSizeEqualToSize(current.size,points)) return 0;
                if (!d->starting) { d->starting = YES; [d start]; return 0; }
                if (!d->started) return 0;
                if (!d->busy && now >= d->resizeAfter && !CGSizeEqualToSize(points,d->requested))
                    return resizeDisplay(d,now) ? 0 : -1;
                if (d->controlEnabled && (!d->input || !CGRectEqualToRect(current,d->bounds))) {
                    [d->input releaseAll];
                    d->bounds = current;
                    d->input = [[RemoteInput alloc] initWithBounds:current];
                }
            } else if (CGMainDisplayID()!=d->display || !CGRectEqualToRect(d->bounds,current)) return -1;
            if (refresh) d->force = YES;
            if (d->packet) {
                int32_t n = (int32_t)d->packet.length;
                if (n+1 > capacity) return -1;
                dst[0] = d->key;
                memcpy(dst+1,d->packet.bytes,n);
                d->packet = nil;
                return n+1;
            }
            if (d->busy || !d->pixels || nowNs < d->nextNs || (!d->fresh && !d->force && now-d->last<1000)) return 0;
            buffer = CVPixelBufferRetain(d->pixels);
            d->busy = YES;
            idr = d->force || now-d->last>=1000;
            d->fresh = d->force = NO;
            // Carry sub-millisecond timing across polls without accumulating
            // a burst of overdue frames after a static screen.
            uint64_t period = 1000000000ull/d->fps;
            if (nowNs-d->nextNs >= period) d->nextNs = nowNs;
            d->nextNs += period;
            d->last = now;
        }
        [d encode:buffer time:now keyframe:idr];
        CVPixelBufferRelease(buffer);
        return 0;
    }
}

uint8_t desktop_remote_event(void *ptr, const uint8_t *bytes, size_t count) {
    @autoreleasepool {
        DisplaySession *d = (__bridge DisplaySession *)ptr;
        @synchronized(d) {
            if (d->virtualDisplay && d->controlEnabled && !d->input) return !d->stopped;
            return !d->stopped && d->input && [d->input handle:bytes length:count];
        }
    }
}

void desktop_remote_close(void *ptr) {
    @autoreleasepool {
        DisplaySession *d = (__bridge_transfer DisplaySession *)ptr;
        [d stop:nil];
        [d->input releaseAll];
        [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:d];
        [NSDistributedNotificationCenter.defaultCenter removeObserver:d];
        if (d->sound) [d->stream removeStreamOutput:d type:SCStreamOutputTypeAudio error:NULL];
        [d->stream removeStreamOutput:d type:SCStreamOutputTypeScreen error:NULL];
        [d->stream stopCaptureWithCompletionHandler:^(NSError *error) {}];
        d->stream = nil;
        d->virtualDisplay = nil;
        if (d->encoder) {
            VTCompressionSessionInvalidate(d->encoder);
            CFRelease(d->encoder);
        }
        if (d->pixels) CVPixelBufferRelease(d->pixels);
    }
}

uint64_t desktop_clipboard(uint8_t action, const uint8_t *input, size_t size, uint8_t *output, size_t capacity) {
    return syncClipboard(action,input,size,output,capacity,NO);
}

uint64_t desktop_drop(uint8_t action, const uint8_t *input, size_t size, uint8_t *output, size_t capacity) {
    return fileDrop(action,input,size,output,capacity);
}

void desktop_drop_zone(float x, float y, float width, float height) {
    @autoreleasepool { dropZone(@"BloodRTC Host",x,y,width,height); }
}
