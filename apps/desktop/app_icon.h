#import <AppKit/AppKit.h>

// Standalone Blood binaries have no Info.plist. The companion Viewer can
// also run inside the Host bundle, whose Finder icon belongs to Host.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char desktopIcon[] = {
#embed DESKTOP_ICON
};
#pragma clang diagnostic pop

__attribute__((constructor)) static void registerDesktopIcon(void) {
    @autoreleasepool {
        // Let Finder and the Dock resolve the bundle icon for the current appearance.
        NSBundle *bundle = NSBundle.mainBundle;
        NSString *executable = [bundle objectForInfoDictionaryKey:@"CFBundleExecutable"];
        if ([bundle objectForInfoDictionaryKey:@"CFBundleIconFile"] &&
            [executable isEqualToString:NSProcessInfo.processInfo.arguments.firstObject.lastPathComponent]) return;

        [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidFinishLaunchingNotification
            object:nil queue:nil usingBlock:^(NSNotification *note) {
                NSData *data = [NSData dataWithBytesNoCopy:(void *)desktopIcon
                    length:sizeof desktopIcon freeWhenDone:NO];
                NSImage *image = [[NSImage alloc] initWithData:data];
                if (image) NSApp.applicationIconImage = image;
            }];
    }
}
