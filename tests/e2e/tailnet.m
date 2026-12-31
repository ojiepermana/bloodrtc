// Compiled in place of DisplaySession.start in a private test workspace.
// Exercise the real VideoToolbox encoder without reading any display pixels.
- (void)start {
    started = YES;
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
    if (sound) {
        __weak SystemSound *target = sound;
        [NSTimer scheduledTimerWithTimeInterval:0.02 repeats:YES block:^(NSTimer *timer) {
            float tone[960];
            for (int i=0; i<960; i++) tone[i] = 0.05f*sinf(2*M_PI*i/96);
            [target appendLeft:tone right:tone count:480];
            [target appendLeft:tone+480 right:tone+480 count:480];
        }];
    }
}
