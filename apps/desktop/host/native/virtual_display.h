// Private CoreGraphics classes. Resolve at runtime so the main display path
// still works on systems without virtual displays.
#import <AppKit/AppKit.h>

@interface StreamlyDisplayDescriptor : NSObject
@property(strong) dispatch_queue_t queue;
@property(copy) NSString *name;
@property unsigned int vendorID, productID, serialNum, serialNumber, maxPixelsWide, maxPixelsHigh;
@property CGSize sizeInMillimeters;
@property CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
@end
@interface StreamlyDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)hz;
@end
@interface StreamlyDisplaySettings : NSObject
@property unsigned int hiDPI;
@property(copy) NSArray *modes;
@end
@interface StreamlyVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(StreamlyDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(StreamlyDisplaySettings *)settings;
@property(readonly) CGDirectDisplayID displayID;
@end

static StreamlyVirtualDisplay *createVirtualDisplay(void) {
    @try {
        StreamlyDisplayDescriptor *desc = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        if (!desc) return nil;
        desc.name = @"Streamly Retina";
        desc.queue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
        desc.vendorID = 0x4252;
        desc.productID = 1;
        desc.serialNum = 1;
        if ([desc respondsToSelector:@selector(setSerialNumber:)]) desc.serialNumber = 1;
        desc.maxPixelsWide = desc.maxPixelsHigh = 3840;
        desc.sizeInMillimeters = CGSizeMake(443,249);
        desc.redPrimary = CGPointMake(.64,.33);
        desc.greenPrimary = CGPointMake(.30,.60);
        desc.bluePrimary = CGPointMake(.15,.06);
        desc.whitePoint = CGPointMake(.3127,.329);
        return [(StreamlyVirtualDisplay *)[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:desc];
    } @catch (NSException *exception) { return nil; }
}

static BOOL applyRetinaSize(StreamlyVirtualDisplay *display, CGSize points) {
    @try {
        StreamlyDisplayMode *mode = [(StreamlyDisplayMode *)[NSClassFromString(@"CGVirtualDisplayMode") alloc]
            initWithWidth:points.width height:points.height refreshRate:60];
        if (!mode) return NO;
        StreamlyDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        settings.hiDPI = 1;
        settings.modes = @[mode];
        return settings && [display applySettings:settings];
    } @catch (NSException *exception) { return NO; }
}

// Keep the 4K pixel budget without cropping taller Retina aspect ratios.
// Keep logical dimensions usable
// for macOS even when the viewer is minimized or unusually narrow.
static CGSize viewerPoints(uint32_t w, uint32_t h) {
    if (!w || !h || w > 16384 || h > 16384) return CGSizeZero;
    double scale = MIN(1920.0/MAX(w,h),sqrt((1920.0*1080.0)/((double)w*h)));
    scale = MIN(scale,MAX(1.0,MAX(640.0/w,480.0/h)));
    return CGSizeMake(MAX(640,floor(w*scale)),MAX(480,floor(h*scale)));
}
