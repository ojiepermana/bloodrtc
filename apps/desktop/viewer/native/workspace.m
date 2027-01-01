#define DESKTOP_ICON "../icons/Viewer.png"
#import "../../app_icon.h"
#import "../../clipboard.h"
#import "../../file_drop.h"
#include <dlfcn.h>

// Load the macOS signaling adapter only in the Finder bundle. The Blood loopback
// demos and their standalone builds need no Swift runtime or application bundle.
typedef int64_t (*Update)(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);

int64_t viewer_workspace(const uint8_t *command, size_t count, const uint8_t *input,
                         size_t size, uint8_t *output, size_t capacity) {
    @autoreleasepool {
        static Update update;
        if (!update) {
            NSURL *path = [NSBundle.mainBundle.privateFrameworksURL URLByAppendingPathComponent:@"ViewerKit.dylib"];
            if (!path) return -1;
            void *lib = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
            if (lib) update = (Update)dlsym(lib, "bloodrtc_desktop_update");
            if (!update) return -1;
        }
        return update(command,count,input,size,output,capacity);
    }
}

// Limit process-switch suppression to the focused remote surface. No global monitor.
void viewer_keyboard(uint8_t active) {
    static NSApplicationPresentationOptions added;
    NSApplicationPresentationOptions options = NSApp.presentationOptions;
    @try {
        if (!active) {
            if (added) NSApp.presentationOptions = options & ~added;
            added = 0;
        } else if (!added && NSApp.active && [NSApp.keyWindow.title isEqualToString:@"Remote Desktop"]) {
            NSApplicationPresentationOptions wanted = options | NSApplicationPresentationDisableProcessSwitching;
            if (!(options & NSApplicationPresentationHideDock)) wanted |= NSApplicationPresentationAutoHideDock;
            NSApp.presentationOptions = wanted;
            added = wanted & ~options;
        }
    } @catch (NSException *exception) {
        // A fullscreen transition can reject presentation changes. The toolbar remains available.
        NSLog(@"Remote keyboard presentation unavailable: %@",exception.name);
    }
}

uint64_t viewer_clipboard(uint8_t action, const uint8_t *input, size_t size, uint8_t *output, size_t capacity) {
    return syncClipboard(action,input,size,output,capacity,YES);
}

uint64_t viewer_drop(uint8_t action, const uint8_t *input, size_t size, uint8_t *output, size_t capacity) {
    return fileDrop(action,input,size,output,capacity);
}

void viewer_drop_zone(float x, float y, float width, float height) {
    @autoreleasepool { dropZone(@"Remote Desktop",x,y,width,height); }
}
