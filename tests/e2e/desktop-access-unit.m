// Use the Host's private converter without exporting a test ABI.
#import "../../apps/desktop/host/native/desktop.m"
#include <assert.h>

// Baseline parameter sets from the Host reference picture.
#define SPS 0x67,0x42,0xc0,0x1f,0xd9,0x06,0x26,0x84,0,0,3,0,4,0,0,3,0,0xc8,0x3c,0x60,0xc9,0x20
#define PPS 0x68,0xcb,0x80,0xbc,0xb2
#define START 0,0,0,1

static NSData *convert(CMFormatDescriptionRef format, const uint8_t *bytes, size_t size) {
    CMBlockBufferRef block;
    CMSampleBufferRef sample;
    assert(CMBlockBufferCreateWithMemoryBlock(NULL, NULL, size, NULL, NULL, 0, size,
        kCMBlockBufferAssureMemoryNowFlag, &block) == noErr);
    assert(CMBlockBufferReplaceDataBytes(bytes, block, 0, size) == noErr);
    assert(CMSampleBufferCreateReady(NULL, block, format, 1, 0, NULL, 1, &size, &sample) == noErr);
    NSData *result = accessUnit(sample);
    CFRelease(sample);
    CFRelease(block);
    return result;
}

int main(void) {
    @autoreleasepool {
        const uint8_t sps[] = {SPS}, pps[] = {PPS};
        const uint8_t *sets[] = {sps, pps};
        const size_t sizes[] = {sizeof sps, sizeof pps};
        CMFormatDescriptionRef format;
        assert(CMVideoFormatDescriptionCreateFromH264ParameterSets(NULL, 2, sets, sizes, 4, &format) == noErr);

        const uint8_t avcc[] = {0,0,0,2,0x06,0x80, 0,0,0,3,0x65,0x88,0x84, 0,0,0,2,0x06,0x80};
        const uint8_t expected[] = {START, SPS, START, PPS, START, 0x65,0x88,0x84};
        assert([convert(format, avcc, sizeof avcc) isEqualToData:[NSData dataWithBytes:expected length:sizeof expected]]);

        const uint8_t headers[] = {START, SPS, START, PPS, START};
        enum { limit = 65536 - sizeof headers };
        uint8_t frame[4 + limit + 1];
        memset(frame + 4, 0x65, limit + 1);
        uint32_t length = CFSwapInt32HostToBig(limit);
        memcpy(frame, &length, 4);
        NSData *full = convert(format, frame, 4 + limit);
        assert(full.length == 65536 && !memcmp(full.bytes, headers, sizeof headers));
        assert(!memcmp((const uint8_t *)full.bytes + sizeof headers, frame + 4, limit));
        length = CFSwapInt32HostToBig(limit + 1);
        memcpy(frame, &length, 4);
        assert(!convert(format, frame, 4 + limit + 1));

        const uint8_t zero[] = {START,0x65,0,0,0,0,0x06};
        const uint8_t overrun[] = {START,0x65,0,0,0,2,0x06};
        const uint8_t truncated[] = {START,0x65,0,0,0};
        const uint8_t missing[] = {START,0x61};
        const uint8_t duplicate[] = {START,0x65,START,0x65};
        assert(!convert(format, zero, sizeof zero));
        assert(!convert(format, overrun, sizeof overrun));
        assert(!convert(format, truncated, sizeof truncated));
        assert(!convert(format, missing, sizeof missing));
        assert(!convert(format, duplicate, sizeof duplicate));
        CFRelease(format);
        puts("PASS 0033 Host AVCC conversion, SEI filtering, size limits and malformed inputs");
    }
}
