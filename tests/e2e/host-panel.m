// Compile as a separate executable so the real Host's preferences stay intact.
#import "../../apps/desktop/host/native/panel.m"
#include <assert.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "--desktop")) {
        sleep(10);
        return 1;
    }
    @autoreleasepool {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
        assert(desktop_panel_enabled() && desktop_panel_prepare());
        NSURL *first = folder;
        uint8_t buf[8192];
        assert(desktop_panel_text(0, buf, sizeof buf));
        size_t n = desktop_panel_text(1, buf, sizeof buf);
        NSString *command = [[NSString alloc] initWithBytes:buf length:n encoding:NSUTF8StringEncoding];
        assert([command containsString:shellQuote(first.path)]);
        assert(!desktop_panel_offer());
        NSURL *offer = [first URLByAppendingPathComponent:@"offer"];
        assert([[NSData data] writeToURL:offer atomically:YES]);
        assert(desktop_panel_offer());
        assert(desktop_panel_launch(0));
        NSTask *child = session;
        assert(child.running && !desktop_panel_launch(0));
        desktop_panel_save(0);
        desktop_panel_stop();
        [child waitUntilExit];
        assert(child.terminationReason == NSTaskTerminationReasonUncaughtSignal);
        assert(!folder && !desktop_panel_enabled() && !desktop_panel_prepare());
        assert(!desktop_panel_launch(0) && !desktop_panel_launch(1));
        assert(!desktop_panel_text(1, buf, sizeof buf));
        assert(![[NSData data] writeToURL:offer atomically:YES]);
        desktop_panel_save(1);
        assert(desktop_panel_prepare() && ![first isEqual:folder]);
        desktop_panel_stop();
        [NSUserDefaults.standardUserDefaults removeObjectForKey:RemoteDisabledKey];
        puts("PASS Remote stops the session, blocks stale offers and restores access");
    }
}
