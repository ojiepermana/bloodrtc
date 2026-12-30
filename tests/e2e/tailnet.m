// Exercise the same signaling adapter and child process as the Blood UI panel.
// The one-use link is sent only to the test controller over a private pipe.
#import "../../apps/desktop/host/native/panel.m"
#include <unistd.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 4) {
            execv("./rtchost", argv);
            return 1;
        }
        if (isatty(STDOUT_FILENO) || !desktop_panel_prepare() || desktop_tail_start()) return 1;
        int result = 1;
        BOOL sent = NO;
        for (int i=0; i<800; i++) {
            @autoreleasepool {
                int state = desktop_tail_poll();
                if (state < 0) { fprintf(stderr, "Tailscale unavailable (%d)\n", state); break; }
                if (state == 1 && !sent) {
                    BOOL lan = getenv("RTC_TEST_LAN") != NULL;
                    NSString *link = nil;
                    for (NSString *line in [networkRows() componentsSeparatedByString:@"\n"]) {
                        NSArray *fields = [line componentsSeparatedByString:@"|"];
                        if (fields.count != 3 || [fields[1] isEqual:@"Tailscale"] == lan) continue;
                        link = networkLink([fields[0] longLongValue]);
                        if (link) break;
                    }
                    if (!link) {
                        if (i > 120) { fprintf(stderr, "No matching interface available\n"); break; }
                        usleep(50000);
                        continue;
                    }
                    puts(link.UTF8String);
                    fflush(stdout);
                    sent = YES;
                }
                if (!session && desktop_panel_offer() && !desktop_panel_launch(0)) break;
                if (session && !session.running) { result = session.terminationStatus; break; }
                usleep(50000);
            }
        }
        desktop_panel_stop();
        return result;
    }
}
