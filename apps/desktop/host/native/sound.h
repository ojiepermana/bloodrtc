#import <CoreMedia/CoreMedia.h>
#import <Foundation/Foundation.h>

@interface SystemSound : NSObject
- (void)capture:(CMSampleBufferRef)sample;
- (void)appendLeft:(const float *)left right:(const float *)right count:(size_t)count;
- (int32_t)read:(uint8_t *)bytes capacity:(size_t)capacity;
@end
