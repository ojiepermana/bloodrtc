// Compiled in place of DisplaySession.start in a private test workspace.
// Exercise the real VideoToolbox encoder without reading any display pixels.
- (void)start {
    if (CVPixelBufferCreate(NULL,width,height,kCVPixelFormatType_32BGRA,
        (__bridge CFDictionaryRef)@{(__bridge id)kCVPixelBufferIOSurfacePropertiesKey:@{}},&pixels)) {
        stopped = YES;
        return;
    }
    CVPixelBufferLockBaseAddress(pixels,0);
    for (size_t y=0; y<height; y++) {
        uint32_t *row = (uint32_t *)((char *)CVPixelBufferGetBaseAddress(pixels)+y*CVPixelBufferGetBytesPerRow(pixels));
        for (size_t x=0; x<width; x++) row[x] = x < width/2 ? 0xffff0000 : 0xff0000ff;
    }
    CVPixelBufferUnlockBaseAddress(pixels,0);
    fresh = YES;
}
