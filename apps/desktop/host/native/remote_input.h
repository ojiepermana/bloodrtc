#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@interface RemoteInput : NSObject
- (instancetype)initWithBounds:(CGRect)bounds;
- (BOOL)handle:(const uint8_t *)bytes length:(size_t)count;
- (void)releaseAll;
@end
