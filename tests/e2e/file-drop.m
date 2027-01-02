// Compiled into the temporary test bundle only. Deliver NSDraggingDestination
// callbacks using a private pasteboard, never Finder or the system clipboard.
@interface FixtureDrag : NSObject
@property(nonatomic) NSPoint draggingLocation;
@property(nonatomic,strong) NSPasteboard *draggingPasteboard;
@end
@implementation FixtureDrag
- (NSDragOperation)draggingSourceOperationMask { return NSDragOperationCopy; }
@end

static void driveDrop(void) {
    if (!dropTarget.window || dropTree) return;
    NSString *role = NSProcessInfo.processInfo.environment[@"STREAMLY_MODE"] ? @"viewer" : @"host";
    NSPoint location = [dropTarget convertPoint:NSMakePoint(dropTarget.bounds.size.width*.25,
        dropTarget.bounds.size.height*.75) toView:nil];
    if (dropViewer && [NSFileManager.defaultManager removeItemAtPath:@"FIXTURE_DIR/pull" error:NULL]) {
        // Deliver ordinary unmodified events through Blood UI and AppKit.
        NSPoint outside = [dropTarget convertPoint:NSMakePoint(-10,10) toView:nil];
        NSPoint positions[] = {location, NSMakePoint(location.x+6,location.y), outside};
        for (int i=0;i<3;i++) {
            NSEvent *event = [NSEvent mouseEventWithType:i ? NSEventTypeLeftMouseDragged : NSEventTypeLeftMouseDown
                location:positions[i] modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                windowNumber:dropTarget.window.windowNumber context:nil eventNumber:i+1 clickCount:1 pressure:1];
            [NSApp postEvent:event atStart:NO];
        }
        return;
    }
    NSString *marker = [@"FIXTURE_DIR" stringByAppendingPathComponent:role];
    if (![NSFileManager.defaultManager removeItemAtPath:marker error:NULL]) return;
    FixtureDrag *info = [FixtureDrag new];
    info.draggingLocation = location;
    info.draggingPasteboard = [NSPasteboard pasteboardWithUniqueName];
    [info.draggingPasteboard clearContents];
    NSURL *source = [NSURL fileURLWithPath:@"FIXTURE_DIR/Proyek 日本語"];
    NSURL *file = [NSURL fileURLWithPath:@"FIXTURE_DIR/empty.txt"];
    if (![info.draggingPasteboard writeObjects:@[source,file]] ||
        [dropTarget draggingEntered:(id)info] != NSDragOperationCopy ||
        ![dropTarget prepareForDragOperation:(id)info] ||
        ![dropTarget performDragOperation:(id)info]) abort();
    [info.draggingPasteboard releaseGlobally];
}

static void fixturePromise(void) {
    if (NSPointInRect([dropTarget convertPoint:dropPress.locationInWindow fromView:nil],dropTarget.bounds)) abort();
    [NSApp postEvent:[NSEvent mouseEventWithType:NSEventTypeLeftMouseUp location:dropPress.locationInWindow
        modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:dropTarget.window.windowNumber
        context:nil eventNumber:4 clickCount:1 pressure:0] atStart:NO];
    dropPress = nil;
    BOOL multiple = dropPromises.count == 2;
    if (![dropPromises.firstObject.userInfo isEqual:@"Proyek 日本語"]) abort();
    BOOL cancel = [NSFileManager.defaultManager removeItemAtPath:@"FIXTURE_DIR/cancel-pull" error:NULL];
    __block NSUInteger pending = dropPromises.count;
    // Simulate Finder requesting destinations out of order, including a rename.
    for (BloodPromise *promise in dropPromises.reverseObjectEnumerator) {
        NSString *name = [dropTarget filePromiseProvider:promise fileNameForType:promise.fileType];
        if ([name isEqual:@"Proyek 日本語"]) name = multiple ? @"Project copy" : @"Renamed";
        else if (![name isEqual:@"empty.txt"]) abort();
        NSURL *target = [[NSURL fileURLWithPath:@"FIXTURE_DIR/Local"] URLByAppendingPathComponent:name];
        [dropTarget filePromiseProvider:promise writePromiseToURL:target completionHandler:^(NSError *error) {
            if ((error != nil) != cancel || !pending) abort();
            if (cancel) {
                if (!--pending) [@"ok" writeToFile:@"FIXTURE_DIR/batch-cancelled" atomically:YES
                    encoding:NSUTF8StringEncoding error:NULL];
                return;
            }
            if (!--pending) [@"ok" writeToFile:multiple ? @"FIXTURE_DIR/batch-done" : @"FIXTURE_DIR/complete"
                atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        }];
    }
}
