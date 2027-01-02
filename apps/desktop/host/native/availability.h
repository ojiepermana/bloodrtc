#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>

// The panel thread owns this state across listener and session restarts.
static NSString *const KeepAwakeKey = @"BloodRTCHostKeepAwake";
enum { AvailabilityOff, AvailabilityOn, AvailabilityMixed, AvailabilityUnknown };

@interface HostAvailability : NSObject
@property BOOL remote, refresh, stale, sleeping, inactive;
@property id activity;
@property uint8_t login, wake;
@end

@implementation HostAvailability
- (void)changed:(NSNotification *)note {
    self.stale = YES;
    if ([note.name isEqual:NSWorkspaceWillSleepNotification]) self.sleeping = YES;
    if ([note.name isEqual:NSWorkspaceDidWakeNotification]) self.sleeping = NO;
    if ([note.name isEqual:NSWorkspaceSessionDidResignActiveNotification]) self.inactive = YES;
    if ([note.name isEqual:NSWorkspaceSessionDidBecomeActiveNotification]) self.inactive = NO;
    if (self.remote && ![note.name isEqual:NSApplicationDidBecomeActiveNotification])
        self.refresh = YES;
}
@end

static HostAvailability *availability;

// Display power alone cannot determine readiness on a headless Mac.
static BOOL activeConsole(NSDictionary *console) {
    return !availability.sleeping && !availability.inactive &&
        [console[(__bridge NSString *)kCGSessionOnConsoleKey] boolValue] &&
        ![console[@"CGSSessionScreenIsLocked"] boolValue];
}

BOOL hostConsoleReady(void) {
    return activeConsole(CFBridgingRelease(CGSessionCopyCurrentDictionary()));
}

void desktop_availability_remote(uint8_t enabled) {
    @autoreleasepool {
        availability.remote = enabled != 0;
        if (!enabled) availability.refresh = NO;
        BOOL keep = enabled && [NSUserDefaults.standardUserDefaults boolForKey:KeepAwakeKey];
        if (keep && !availability.activity) {
            availability.activity = [NSProcessInfo.processInfo
                beginActivityWithOptions:NSActivityIdleSystemSleepDisabled
                reason:@"Keep this Mac available for BloodRTC Remote"];
        } else if (!keep && availability.activity) {
            [NSProcessInfo.processInfo endActivity:availability.activity];
            availability.activity = nil;
        }
    }
}

void desktop_availability_stop(void) {
    @autoreleasepool {
        if (!availability) return;
        [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:availability];
        [NSNotificationCenter.defaultCenter removeObserver:availability];
        desktop_availability_remote(0);
        availability = nil;
    }
}

void desktop_availability_start(uint8_t enabled) {
    @autoreleasepool {
        desktop_availability_stop();
        availability = [HostAvailability new];
        availability.stale = YES;
        for (NSString *name in @[NSWorkspaceWillSleepNotification, NSWorkspaceDidWakeNotification,
                                 NSWorkspaceSessionDidResignActiveNotification, NSWorkspaceSessionDidBecomeActiveNotification])
            [NSWorkspace.sharedWorkspace.notificationCenter addObserver:availability
                selector:@selector(changed:) name:name object:nil];
        [NSNotificationCenter.defaultCenter addObserver:availability selector:@selector(changed:)
            name:NSApplicationDidBecomeActiveNotification object:nil];
        desktop_availability_remote(enabled);
    }
}

uint8_t desktop_availability_refresh(void) {
    BOOL refresh = availability.refresh;
    availability.refresh = NO;
    return refresh;
}

// pmset -g custom reports separate settings for battery, AC and UPS.
static uint8_t wakeStatus(NSString *settings) {
    uint8_t result = AvailabilityUnknown;
    for (NSString *line in [settings componentsSeparatedByString:@"\n"]) {
        NSScanner *scanner = [NSScanner scannerWithString:line];
        NSString *key, *value;
        NSCharacterSet *spaces = NSCharacterSet.whitespaceAndNewlineCharacterSet;
        if (![scanner scanUpToCharactersFromSet:spaces intoString:&key] || ![key isEqual:@"womp"]) continue;
        if (![scanner scanUpToCharactersFromSet:spaces intoString:&value] || !scanner.isAtEnd ||
            (![value isEqual:@"0"] && ![value isEqual:@"1"])) return AvailabilityUnknown;
        uint8_t status = [value isEqual:@"1"] ? AvailabilityOn : AvailabilityOff;
        if (result == AvailabilityUnknown) result = status;
        else if (result != status) result = AvailabilityMixed;
    }
    return result;
}

static uint8_t readWakeStatus(void) {
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/pmset"];
    task.arguments = @[@"-g", @"custom"];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    if (![task launchAndReturnError:nil]) return AvailabilityUnknown;
    NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];
    if (task.terminationStatus != 0) return AvailabilityUnknown;
    return wakeStatus([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]);
}

static BOOL hostBundle(void) {
    return [NSBundle.mainBundle.bundleIdentifier isEqual:@"local.bloodrtc.host"] &&
           [NSBundle.mainBundle.bundleURL.pathExtension isEqual:@"app"];
}

static uint8_t loginStatus(void) {
    if (@available(macOS 13.0, *)) {
        switch (SMAppService.mainAppService.status) {
            case SMAppServiceStatusEnabled: return AvailabilityOn;
            case SMAppServiceStatusNotRegistered: return AvailabilityOff;
            case SMAppServiceStatusRequiresApproval: return AvailabilityMixed;
            case SMAppServiceStatusNotFound: return AvailabilityUnknown;
        }
    }
    return AvailabilityUnknown;
}

// Fields: 0 keep awake, 1 start at login, 2 wake on LAN. State 2 means
// approval required for login, or different settings for each power source.
uint8_t desktop_availability_status(uint8_t field) {
    @autoreleasepool {
        if (!availability || field > 2) return AvailabilityUnknown;
        if (field == 0) return [NSUserDefaults.standardUserDefaults boolForKey:KeepAwakeKey];
        if (!hostBundle()) return AvailabilityUnknown;
        if (availability.stale) {
            availability.stale = NO;
            availability.login = loginStatus();
            availability.wake = readWakeStatus();
        }
        return field == 1 ? availability.login : availability.wake;
    }
}

static BOOL changeLogin(void) {
    if (@available(macOS 13.0, *)) {
        SMAppService *app = SMAppService.mainAppService;
        switch (app.status) {
            case SMAppServiceStatusEnabled: return [app unregisterAndReturnError:nil];
            case SMAppServiceStatusNotRegistered: return [app registerAndReturnError:nil];
            case SMAppServiceStatusRequiresApproval:
                [SMAppService openSystemSettingsLoginItems];
                return YES;
            case SMAppServiceStatusNotFound: return NO;
        }
    }
    return NO;
}

static BOOL changeWake(void) {
    uint8_t status = readWakeStatus();
    if (status == AvailabilityUnknown) return NO;
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"Change Wake on LAN for this Mac?";
    alert.informativeText = @"This changes Wake for network access for every power source, including battery. "
        "The setting stays in effect after BloodRTC Host quits. macOS may ask for administrator approval.";
    [alert addButtonWithTitle:@"Cancel"];
    if (status != AvailabilityOn) [alert addButtonWithTitle:@"Turn On"];
    if (status != AvailabilityOff) [alert addButtonWithTitle:@"Turn Off"];
    NSModalResponse choice = [alert runModal];
    if (choice != NSAlertSecondButtonReturn && choice != NSAlertThirdButtonReturn) return YES;
    BOOL enable = status != AvailabilityOn && choice == NSAlertSecondButtonReturn;
    // No network, preferences or user strings enter either privileged command.
    NSAppleScript *script = [[NSAppleScript alloc] initWithSource:enable
        ? @"do shell script \"/usr/bin/pmset -a womp 1\" with administrator privileges"
        : @"do shell script \"/usr/bin/pmset -a womp 0\" with administrator privileges"];
    NSDictionary *error = nil;
    if (![script executeAndReturnError:&error]) {
        NSInteger code = [error[NSAppleScriptErrorNumber] integerValue];
        return code == -128 || code == errAuthorizationCanceled;
    }
    return readWakeStatus() == (enable ? AvailabilityOn : AvailabilityOff);
}

uint8_t desktop_availability_action(uint8_t field) {
    @autoreleasepool {
        if (!availability || field > 2) return 0;
        if (field == 0) {
            [NSUserDefaults.standardUserDefaults setBool:!desktop_availability_status(0) forKey:KeepAwakeKey];
            desktop_availability_remote(availability.remote);
            return 1;
        }
        if (!hostBundle()) return 0;
        BOOL success = field == 1 ? changeLogin() : changeWake();
        availability.stale = YES;
        return success;
    }
}
