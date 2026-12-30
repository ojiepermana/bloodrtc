// Compile as a separate executable so the real Host's preferences stay intact.
#import "../../apps/desktop/host/native/panel.m"
#include <assert.h>

int main(void) {
    @autoreleasepool {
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
