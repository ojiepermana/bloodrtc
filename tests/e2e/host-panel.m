// Run as a separate executable so preferences never touch the installed Host.
#import "../../apps/desktop/host/native/panel.m"
#include <assert.h>
#include <unistd.h>

static void toggle(HostPanel *panel, NSControlStateValue state) {
    NSSwitch *control = panel.remoteSwitch;
    control.state = state;
    assert([control sendAction:control.action to:control.target]);
}

int main(int argc, char **argv) {
    // Stand in for the two child processes without requiring screen capture.
    if (argc == 3 && !strcmp(argv[1], "--desktop")) {
        sleep(10);
        return 1;
    }
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
        HostPanel *panel = [HostPanel new];
        [panel show];
        assert(panel.folder && panel.timer.valid && panel.open.enabled);
        NSURL *first = panel.folder;
        NSTimer *oldTimer = panel.timer;
        panel.viewerURL = NSBundle.mainBundle.executableURL;
        [panel.open performClick:nil];
        NSTask *viewer = panel.viewer;
        assert(viewer.running);
        NSURL *offer = [first URLByAppendingPathComponent:@"offer"];
        assert([[NSData data] writeToURL:offer atomically:YES]);
        [panel poll:oldTimer];
        NSTask *session = panel.session;
        assert(session.running);

        toggle(panel, NSControlStateValueOff);
        [session waitUntilExit];
        [viewer waitUntilExit];
        assert(session.terminationReason == NSTaskTerminationReasonUncaughtSignal);
        assert(viewer.terminationReason == NSTaskTerminationReasonUncaughtSignal);
        assert(!panel.folder && !oldTimer.valid && !panel.open.enabled && !panel.commandButton.enabled);
        assert(![NSFileManager.defaultManager fileExistsAtPath:first.path]);
        assert(![[NSData data] writeToURL:offer atomically:YES]);
        [panel openViewer:nil];
        [panel poll:oldTimer];
        assert(!panel.session && !panel.viewer);
        [panel shutdown:nil];
        [panel.window orderOut:nil];

        HostPanel *next = [HostPanel new];
        [next show];
        assert(next.remoteSwitch.state == NSControlStateValueOff && !next.folder);
        toggle(next, NSControlStateValueOn);
        assert(next.timer.valid && next.open.enabled && next.commandButton.enabled);
        assert(next.folder && ![first isEqual:next.folder]);
        [next shutdown:nil];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
        puts("PASS Remote stops both processes, blocks stale offers and restores access");
    }
}
