// Only local socket pairs and a Service Management test double. Do not
// install a service or modify the user's Login Items settings.
#import <ServiceManagement/ServiceManagement.h>
#include <assert.h>
#define main standby_main
#import "../../apps/desktop/host/native/standby.m"
#undef main

static BOOL remote, denyRemoval, approveImmediately, settingsOpened;
static SMAppServiceStatus state;
uint8_t desktop_panel_enabled(void) { return remote; }

@interface StandbyFixture : NSObject
@property (class, readonly) StandbyFixture *mainBundle;
@property (readonly) SMAppServiceStatus status;
@property (readonly) NSString *bundleIdentifier;
@end
@implementation StandbyFixture
+ (StandbyFixture *)mainBundle { return [self new]; }
- (NSString *)bundleIdentifier { return @"local.streamly.host"; }
+ (instancetype)daemonServiceWithPlistName:(NSString *)name {
    assert([name isEqual:@"local.streamly.standby.plist"]);
    return [self new];
}
+ (void)openSystemSettingsLoginItems { settingsOpened = YES; }
- (SMAppServiceStatus)status { return state; }
- (BOOL)registerAndReturnError:(NSError **)error {
    assert(remote && state == SMAppServiceStatusNotRegistered);
    state = approveImmediately ? SMAppServiceStatusEnabled : SMAppServiceStatusRequiresApproval;
    return approveImmediately;
}
- (BOOL)unregisterAndReturnError:(NSError **)error {
    if (denyRemoval) return NO;
    state = SMAppServiceStatusNotRegistered;
    return YES;
}
@end

#define NSBundle StandbyFixture
#define SMAppService StandbyFixture
#import "../../apps/desktop/host/native/standby.h"
#undef SMAppService
#undef NSBundle

static NSString *exchange(NSString *request, BOOL atLogin) {
    int pair[2];
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    assert(configure(pair[0]));
    NSData *data = [request dataUsingEncoding:NSASCIIStringEncoding];
    assert(write(pair[1], data.bytes, data.length) == data.length);
    shutdown(pair[1], SHUT_WR);
    serve(pair[0], @"192.168.1.12", ^BOOL { return atLogin; });
    close(pair[0]);
    char reply[1024];
    ssize_t n = read(pair[1], reply, sizeof reply);
    close(pair[1]);
    assert(n >= 0 && n < sizeof reply);
    return [[NSString alloc] initWithBytes:reply length:n encoding:NSASCIIStringEncoding];
}

int main(void) {
    @autoreleasepool {
        assert(atLoginWindow(0, nil) && atLoginWindow(0, @"loginwindow"));
        assert(!atLoginWindow(501, nil) && !atLoginWindow(0, @"root") && !atLoginWindow(501, @"user"));
        uint32_t mask = inet_addr("255.255.255.0");
        assert(sameLAN((struct in_addr){inet_addr("192.168.1.9")}, @"192.168.1.12", mask));
        assert(!sameLAN((struct in_addr){inet_addr("192.168.2.9")}, @"192.168.1.12", mask));
        assert(!sameLAN((struct in_addr){inet_addr("100.64.0.8")}, @"100.64.0.10", mask));

        NSString *probe = @"GET / HTTP/1.1\r\nHost: 192.168.1.12:7445\r\nX-Streamly-Status: 1\r\n\r\n";
        NSString *reply = exchange(probe, YES);
        assert([reply hasPrefix:@"HTTP/1.1 200 OK\r\n"]);
        assert([reply hasSuffix:@"\r\n\r\n{\"service\":\"Streamly\",\"name\":\"\",\"state\":\"loggedOut\"}"]);
        assert(!exchange(probe, NO).length);
        assert([exchange([probe stringByAppendingString:probe], YES) hasPrefix:@"HTTP/1.1 503 "]);
        for (NSString *line in @[@"POST /offer", @"POST /viewer", @"GET /viewer/challenge"]) {
            reply = exchange([probe stringByReplacingOccurrencesOfString:@"GET /" withString:line], YES);
            assert([reply hasPrefix:@"HTTP/1.1 503 Service Unavailable\r\nX-Streamly-State: loggedOut\r\n"]);
            assert([reply hasSuffix:@"\r\n\r\n"]);
        }
        for (NSString *header in @[@"Other: 1", @"X-Streamly-Status: 1\r\nHost: 192.168.1.12:7445",
                                   @"X-Streamly-Status: 1\r\nTransfer-Encoding: chunked"]) {
            reply = exchange([probe stringByReplacingOccurrencesOfString:@"X-Streamly-Status: 1" withString:header], YES);
            assert([reply hasPrefix:@"HTTP/1.1 503 "]);
        }
        assert(!exchange(@"GET / HTTP/1.1\r\n", YES).length);

        assert(desktop_standby_status() == 0 && !desktop_standby_action());
        remote = YES;
        assert(desktop_standby_action() && settingsOpened && desktop_standby_status() == 2);
        remote = NO;
        assert(desktop_standby_disable() && desktop_standby_status() == 0);
        remote = approveImmediately = YES;
        assert(desktop_standby_action() && desktop_standby_status() == 1);
        denyRemoval = YES;
        assert(!desktop_standby_disable() && desktop_standby_status() == 1);
        denyRemoval = NO;
        assert(desktop_standby_action() && desktop_standby_status() == 0);
        state = SMAppServiceStatusNotFound;
        assert(desktop_standby_status() == 3 && desktop_standby_disable() && !desktop_standby_action());
        puts("PASS standby registration, logout handoff and LAN status only");
    }
}
