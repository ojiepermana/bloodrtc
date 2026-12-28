// A job owns one independent IDR, including its format. The UI is the only
// consumer. Closing a window drops its reference without waiting for VT.
#include <CoreFoundation/CoreFoundation.h>
#include <CoreMedia/CoreMedia.h>
#include <CoreVideo/CoreVideo.h>
#include <VideoToolbox/VideoToolbox.h>
#include <dispatch/dispatch.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>

typedef struct {
    atomic_uint refs;
    atomic_bool ready;
    CMSampleBufferRef sample;
    CVPixelBufferRef pixels;
} ViewerPicture;

void viewer_release(ViewerPicture *job) {
    if (atomic_fetch_sub(&job->refs, 1) == 1) {
        CFRelease(job->sample);
        CVPixelBufferRelease(job->pixels);
        free(job);
    }
}

static void output(void *context, void *source, OSStatus status, VTDecodeInfoFlags flags,
                   CVImageBufferRef image, CMTime pts, CMTime duration) {
    ViewerPicture *job = context;
    if (!status && !(flags & kVTDecodeInfo_FrameDropped) && image && !job->pixels &&
        CVPixelBufferGetPixelFormatType(image) == kCVPixelFormatType_32BGRA)
        job->pixels = CVPixelBufferRetain(image);
}

static void decode(void *context) {
    ViewerPicture *job = context;
    VTDecompressionSessionRef decoder = NULL;
    VTDecompressionOutputCallbackRecord callback = {output, job};
    int32_t bgra = kCVPixelFormatType_32BGRA;
    CFNumberRef format = CFNumberCreate(NULL, kCFNumberSInt32Type, &bgra);
    CFDictionaryRef surface = CFDictionaryCreate(NULL, NULL, NULL, 0, NULL, NULL);
    const void *keys[] = {kCVPixelBufferPixelFormatTypeKey, kCVPixelBufferMetalCompatibilityKey,
                          kCVPixelBufferIOSurfacePropertiesKey};
    const void *values[] = {format, kCFBooleanTrue, surface};
    CFDictionaryRef attrs = CFDictionaryCreate(NULL, keys, values, 3,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    OSStatus status = VTDecompressionSessionCreate(NULL,
        CMSampleBufferGetFormatDescription(job->sample), NULL, attrs, &callback, &decoder);
    CFRelease(attrs);
    CFRelease(surface);
    CFRelease(format);
    if (!status) {
        // No asynchronous or temporal flags. The callback runs before return.
        status = VTDecompressionSessionDecodeFrame(decoder, job->sample, 0, NULL, NULL);
        VTDecompressionSessionInvalidate(decoder);
        CFRelease(decoder);
    }
    if (status && job->pixels) {
        CVPixelBufferRelease(job->pixels);
        job->pixels = NULL;
    }
    atomic_store(&job->ready, true);
    viewer_release(job);
}

ViewerPicture *viewer_submit(const uint8_t *sps, size_t ns, const uint8_t *pps, size_t np,
                             const uint8_t *idr, size_t size) {
    const uint8_t *parameters[] = {sps, pps};
    size_t lengths[] = {ns, np};
    ViewerPicture *job = NULL;
    CMVideoFormatDescriptionRef format = NULL;
    CMBlockBufferRef block = NULL;
    if (!ns || !np || !size || size > UINT32_MAX ||
        CMVideoFormatDescriptionCreateFromH264ParameterSets(NULL, 2, parameters, lengths, 4, &format))
        return NULL;
    CMVideoDimensions dims = CMVideoFormatDescriptionGetDimensions(format);
    if (dims.width <= 0 || dims.height <= 0 || dims.width > 128 || dims.height > 80)
        goto end;
    size_t bytes = size + 4;
    uint32_t prefix = CFSwapInt32HostToBig((uint32_t)size);
    if (CMBlockBufferCreateWithMemoryBlock(NULL, NULL, bytes, NULL, NULL, 0, bytes, 0, &block) ||
        CMBlockBufferReplaceDataBytes(&prefix, block, 0, 4) ||
        CMBlockBufferReplaceDataBytes(idr, block, 4, size)) goto end;
    job = calloc(1, sizeof(*job));
    if (!job) goto end;
    if (CMSampleBufferCreateReady(NULL, block, format, 1, 0, NULL, 1, &bytes, &job->sample)) {
        free(job);
        job = NULL;
        goto end;
    }
    atomic_init(&job->refs, 2);
    atomic_init(&job->ready, false);
    dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), job, decode);
end:
    if (block) CFRelease(block);
    CFRelease(format);
    return job;
}

int32_t viewer_ready(ViewerPicture *job) { return atomic_load(&job->ready); }
CVPixelBufferRef viewer_pixels(ViewerPicture *job) { return job->pixels; }
size_t viewer_width(CVPixelBufferRef p) { return CVPixelBufferGetWidth(p); }
size_t viewer_height(CVPixelBufferRef p) { return CVPixelBufferGetHeight(p); }
