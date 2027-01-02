// The Host is the only place that can request registration. The helper
// has no access to the Host's preferences or to any user session.
#import <ServiceManagement/ServiceManagement.h>

uint8_t desktop_panel_enabled(void);

API_AVAILABLE(macos(13.0))
static SMAppService *standbyService(void) {
    NSBundle *app = NSBundle.mainBundle;
    if (![app.bundleIdentifier isEqual:@"local.streamly.host"]) return nil;
    return [SMAppService daemonServiceWithPlistName:@"local.streamly.standby.plist"];
}

// Read the actual registration state, including changes from System Settings.
uint8_t desktop_standby_status(void) {
    @autoreleasepool {
        if (@available(macOS 13.0, *)) {
            SMAppService *service = standbyService();
            if (!service) return 3;
            switch (service.status) {
                case SMAppServiceStatusNotRegistered: return 0;
                case SMAppServiceStatusEnabled: return 1;
                case SMAppServiceStatusRequiresApproval: return 2;
                case SMAppServiceStatusNotFound: return 3;
            }
        }
        return 3;
    }
}

// Remote Off also cancels outstanding approvals. Do not report success
// when macOS refused to unregister an existing service.
uint8_t desktop_standby_disable(void) {
    @autoreleasepool {
        if (@available(macOS 13.0, *)) {
            SMAppService *service = standbyService();
            SMAppServiceStatus status = service.status;
            if (!service || status == SMAppServiceStatusNotRegistered || status == SMAppServiceStatusNotFound) return 1;
            return [service unregisterAndReturnError:nil] || service.status == SMAppServiceStatusNotRegistered;
        }
        return 1;
    }
}

uint8_t desktop_standby_action(void) {
    @autoreleasepool {
        if (@available(macOS 13.0, *)) {
            SMAppService *service = standbyService();
            if (!service || service.status == SMAppServiceStatusNotFound) return 0;
            if (service.status != SMAppServiceStatusNotRegistered) return desktop_standby_disable();
            if (!desktop_panel_enabled()) return 0;
            BOOL registered = [service registerAndReturnError:nil];
            // A new daemon can be registered but pending administrator approval.
            if (service.status == SMAppServiceStatusRequiresApproval) {
                [SMAppService openSystemSettingsLoginItems];
                return 1;
            }
            return registered || service.status == SMAppServiceStatusEnabled;
        }
        return 0;
    }
}
