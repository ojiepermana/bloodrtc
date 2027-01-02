// Use a private defaults domain even when the real Host is running.
#import <AppKit/AppKit.h>
#import "../../apps/desktop/host/native/virtual_display.h"
#import <ServiceManagement/ServiceManagement.h>
static NSUserDefaults *store;
@interface TestPreferences : NSObject
@end
@implementation TestPreferences
+ (NSUserDefaults *)standardUserDefaults { return store; }
@end
#define NSUserDefaults TestPreferences
#import "../../apps/desktop/host/native/panel.m"
#import "../../apps/desktop/host/native/tray.m"
#undef NSUserDefaults
#include <assert.h>

static NSButton *menuButton(NSInteger tag) {
    for (NSView *view in tray.menu.contentViewController.view.subviews)
        if ([view isKindOfClass:NSButton.class] && view.tag == tag) return (NSButton *)view;
    return nil;
}

static void testAvailability(void) {
    // Only exercise the sizing function here, without creating a display.
    (void)createVirtualDisplay;
    (void)applyRetinaSize;
    assert(CGSizeEqualToSize(viewerPoints(1710,1107),CGSizeMake(1710,1107)));
    assert(CGSizeEqualToSize(viewerPoints(1107,1710),CGSizeMake(1107,1710)));
    assert(CGSizeEqualToSize(viewerPoints(0,600),CGSizeZero));
    assert(CGSizeEqualToSize(viewerPoints(3840,2160),CGSizeMake(1920,1080)));
    CGSize square = viewerPoints(2048,2048);
    assert(square.width == square.height && square.width*square.height <= 1920*1080);
    assert(wakeStatus(@"AC Power:\n womp   1\n") == 1);
    assert(wakeStatus(@"Battery Power:\n womp\t0\nAC Power:\n womp 0\n") == 0);
    assert(wakeStatus(@"Battery Power:\n womp\t0\nAC Power:\n womp 1\n") == 2);
    assert(wakeStatus(@"AC Power:\n sleep 0\n") == 3);
    assert(wakeStatus(@"womp 11\n") == 3);
    assert(wakeStatus(@"womp 0 junk\n") == 3);

    // This CLI fixture cannot register login items or prompt for privileges.
    assert(!hostBundle());
    desktop_availability_start(0);
    assert(!desktop_availability_action(1) && !desktop_availability_action(2));
    assert(!desktop_availability_status(0) && !availability.activity);
    assert(desktop_availability_action(0) && !availability.activity);
    desktop_availability_remote(1);
    assert(availability.activity && desktop_availability_status(0));
    desktop_availability_remote(0);
    assert(!availability.activity && desktop_availability_status(0));
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace postNotificationName:NSWorkspaceDidWakeNotification object:nil];
    assert(!desktop_availability_refresh());
    desktop_availability_stop();
    desktop_availability_start(1);
    assert(availability.activity);
    NSString *onConsole = (__bridge NSString *)kCGSessionOnConsoleKey;
    NSDictionary *active = @{onConsole:@YES};
    assert(!activeConsole(nil) && !activeConsole(@{onConsole:@NO}));
    assert(!activeConsole(@{onConsole:@YES, @"CGSSessionScreenIsLocked":@YES}));
    assert(activeConsole(active));
    [workspace postNotificationName:NSWorkspaceScreensDidSleepNotification object:nil];
    assert(activeConsole(active));
    [workspace postNotificationName:NSWorkspaceWillSleepNotification object:nil];
    assert(!activeConsole(active));
    [workspace postNotificationName:NSWorkspaceDidWakeNotification object:nil];
    assert(activeConsole(active) && desktop_availability_refresh() && !desktop_availability_refresh());
    [workspace postNotificationName:NSWorkspaceSessionDidResignActiveNotification object:nil];
    assert(!activeConsole(active));
    [workspace postNotificationName:NSWorkspaceSessionDidBecomeActiveNotification object:nil];
    assert(activeConsole(active) && desktop_availability_refresh() && !desktop_availability_refresh());
    assert(desktop_availability_action(0) && !availability.activity);
    desktop_availability_stop();
    assert(!availability);
    puts("PASS wake settings, Remote-scoped idle sleep prevention, console readiness and wake/session refresh");
}

int main(void) {
    @autoreleasepool {
        NSString *suite = [@"local.bloodrtc.test." stringByAppendingString:NSUUID.UUID.UUIDString];
        store = [[NSUserDefaults alloc] initWithSuiteName:suite];
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        assert(desktop_tray_install());
        desktop_tray_status(1);
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
        // Wait for macOS to attach the status button to the menu bar.
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2];
        while (!tray.item.button.window.visible && deadline.timeIntervalSinceNow > 0)
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        for (uint8_t state = 0; state <= 4; state++) {
            desktop_tray_status(state);
            assert(tray.item.button.image.isTemplate && tray.item.button.image.size.width == 22);
            assert(tray.item.button.image.TIFFRepresentation.length > 0);
            assert([tray.item.button.toolTip containsString:@"Streamly Host"]);
            [tray.item.button performClick:nil];
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
            assert(tray.menu.shown && tray.menu.contentSize.height > 120);
            assert(menuButton(ShowHost) && menuButton(QuitHost));
            assert([menuButton(ToggleRemote).title isEqual:state ? @"Turn Remote Off" : @"Turn Remote On"]);
            assert((menuButton(StopSharing) != nil) == (state == 3));
            assert((menuButton(DenyRequest) != nil) == (state == 2));
            if (state == 1) {
                NSButton *link = [tray row:@"Test" icon:@"doc.on.doc" action:LinkBase+7];
                [link performClick:nil];
                assert(desktop_tray_action() == LinkBase+7 && tray.menu.shown);
                desktop_tray_copied(1);
                assert([tray.feedback.stringValue isEqual:@"Link copied"]);
            }
            NSInteger tag = state == 2 ? DenyRequest : state == 3 ? StopSharing :
                state == 0 ? ToggleRemote : state == 4 ? QuitHost : ShowHost;
            [menuButton(tag) performClick:nil];
            assert(!tray.menu.shown && desktop_tray_action() == tag && !desktop_tray_action());
        }
        desktop_tray_remove();
        assert(!tray);
        puts("PASS menu bar dropdown actions, status and removal");

        testAvailability();
        assert(desktop_panel_enabled() && desktop_panel_prepare());
        NSURL *first = folder;
        uint8_t buf[8192];
        size_t n = desktop_panel_text(3, buf, sizeof buf);
        NSString *path = [[NSString alloc] initWithBytes:buf length:n encoding:NSUTF8StringEncoding];
        assert([path isEqual:first.path]);
        assert(!desktop_panel_text(4, buf, sizeof buf) && !desktop_panel_text(5, buf, sizeof buf));
        assert(!desktop_panel_offer());
        NSURL *offer = [first URLByAppendingPathComponent:@"offer"];
        assert([[NSData data] writeToURL:offer atomically:YES]);
        assert(desktop_panel_offer());
        desktop_panel_save(0);
        desktop_panel_stop();
        assert(!folder && !desktop_panel_enabled() && !desktop_panel_prepare());
        assert(!desktop_panel_text(3, buf, sizeof buf));
        assert(![[NSData data] writeToURL:offer atomically:YES]);
        desktop_panel_save(1);
        assert(desktop_panel_prepare() && ![first isEqual:folder]);
        desktop_panel_stop();
        [store removePersistentDomainForName:suite];
        puts("PASS Remote clears the session folder, blocks stale offers and restores access");
    }
}
