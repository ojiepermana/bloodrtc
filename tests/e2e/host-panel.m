// Compile as a separate executable so the real Host's preferences stay intact.
#import "../../apps/desktop/host/native/panel.m"
#import "../../apps/desktop/host/native/tray.m"
#include <assert.h>

static NSButton *menuButton(NSInteger tag) {
    for (NSView *view in tray.menu.contentViewController.view.subviews)
        if ([view isKindOfClass:NSButton.class] && view.tag == tag) return (NSButton *)view;
    return nil;
}

int main(void) {
    @autoreleasepool {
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
            assert(tray.item.button.image || tray.item.button.title.length);
            assert([tray.item.button.toolTip containsString:@"BloodRTC Host"]);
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

        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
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
        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
        puts("PASS Remote clears the session folder, blocks stale offers and restores access");
    }
}
