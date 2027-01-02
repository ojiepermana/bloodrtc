#define DESKTOP_ICON "../icons/Viewer.png"
#import "../../app_icon.h"
#import "../../clipboard.h"
#import "../../file_drop.h"
#include <dlfcn.h>
#import "../../single_instance.h"

int32_t viewer_instance_start(const uint8_t *address, size_t length) {
    return claimDesktopInstance("viewer", address, length);
}

size_t viewer_instance_launch(uint8_t *packet, size_t capacity) {
    return takeDesktopLaunch(packet, capacity);
}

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

uint8_t viewer_input_active(void) {
    NSWindow *window = NSApp.keyWindow;
    return NSApp.active && [window.title isEqualToString:@"Remote Desktop"] &&
        window.visible && !window.miniaturized && !window.attachedSheet;
}

// The video rectangle is in top-left content points. Clamp only when the
// local cursor crosses it. Never disassociate the system mouse or hide it.
uint8_t viewer_confine_pointer(float x, float y, float width, float height) {
    @autoreleasepool {
        if (!viewer_input_active() || width < 2 || height < 2) return 0;
        NSWindow *window = NSApp.keyWindow;
        NSView *view = window.contentView;
        NSRect bounds = view.bounds;
        NSRect video = NSMakeRect(x, view.isFlipped ? y : NSMaxY(bounds)-y-height, width, height);
        NSRect area = [window convertRectToScreen:[view convertRect:NSIntersectionRect(bounds,video) toView:nil]];
        NSScreen *primary = NSScreen.screens.firstObject;
        if (!window.screen) return 0;
        area = NSIntersectionRect(area, window.screen.frame);
        if (!primary || area.size.width < 2 || area.size.height < 2) return 0;
        NSPoint point = NSEvent.mouseLocation;
        if (NSPointInRect(point, area)) return 1;
        CGFloat tx = MAX(NSMinX(area)+1, MIN(NSMaxX(area)-1, point.x));
        CGFloat ty = MAX(NSMinY(area)+1, MIN(NSMaxY(area)-1, point.y));
        return CGWarpMouseCursorPosition(CGPointMake(tx, NSMaxY(primary.frame)-ty)) == kCGErrorSuccess;
    }
}

// AppKit can resolve menu shortcuts before dispatching a keyDown event.
// Temporarily remove only this application's equivalents while locked.
static void suspendMenuKeys(NSMenu *menu, NSMapTable<NSMenuItem *, NSString *> *saved) {
    for (NSMenuItem *item in menu.itemArray) {
        if (item.submenu) suspendMenuKeys(item.submenu, saved);
        if (item.keyEquivalent.length) {
            [saved setObject:item.keyEquivalent forKey:item];
            item.keyEquivalent = @"";
        }
    }
}

void viewer_keyboard(uint8_t active, uint8_t locked) {
    static NSMapTable<NSMenuItem *, NSString *> *saved;
    if (locked && !saved) {
        saved = [NSMapTable weakToStrongObjectsMapTable];
        suspendMenuKeys(NSApp.mainMenu, saved);
    } else if (!locked && saved) {
        for (NSMenuItem *item in saved) item.keyEquivalent = [saved objectForKey:item];
        saved = nil;
    }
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
