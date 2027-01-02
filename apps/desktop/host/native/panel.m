#import "tailnet.h"
#import "availability.h"
#import "standby.h"
#import "../../single_instance.h"

int32_t desktop_instance_start(void) {
    return claimDesktopInstance("host", NULL, 0);
}

uint8_t desktop_instance_reopen(void) {
    uint8_t marker;
    return takeDesktopLaunch(&marker, 1) == 1;
}

// The development publisher creates this private directory just before Quit.
// Ignore stale markers after an interrupted build or PID reuse.
uint8_t desktop_build_restart(void) {
    @autoreleasepool {
        NSString *parent = desktopSocketPath("host").stringByDeletingLastPathComponent;
        NSString *name = [NSString stringWithFormat:@"local.bloodrtc.rebuild.%d", getpid()];
        NSString *path = [parent stringByAppendingPathComponent:name];
        struct stat st;
        if (!path || lstat(path.fileSystemRepresentation, &st) || !S_ISDIR(st.st_mode) ||
            st.st_uid != geteuid() || (st.st_mode & 0077)) return 0;
        time_t age = time(NULL) - st.st_birthtimespec.tv_sec;
        return age >= 0 && age <= 30;
    }
}

// One local host per process. The Blood UI event loop owns these resources.
static NSString *const RemoteDisabledKey = @"BloodRTCHostRemoteDisabled";
static NSURL *folder;

size_t desktop_panel_text(uint8_t command, uint8_t *dst, size_t capacity) {
    @autoreleasepool {
        NSString *value;
        if (command == 6) value = viewerCode();
        else if (command == 3) value = folder.path;
        else if (command == 4) value = tail_address();
        else if (command == 5) value = browserPeer();
        else if (command == 2) value = networkRows();
        else return 0;
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        if (data.length > capacity) return 0;
        [data getBytes:dst length:data.length];
        return data.length;
    }
}

size_t desktop_panel_link(uint64_t key, uint8_t *dst, size_t capacity) {
    @autoreleasepool {
        NSData *data = [networkLink(key) dataUsingEncoding:NSUTF8StringEncoding];
        if (data.length > capacity) return 0;
        [data getBytes:dst length:data.length];
        return data.length;
    }
}

uint8_t desktop_panel_enabled(void) {
    return ![NSUserDefaults.standardUserDefaults boolForKey:RemoteDisabledKey];
}

uint8_t desktop_panel_save(uint8_t enabled) {
    [NSUserDefaults.standardUserDefaults setBool:!enabled forKey:RemoteDisabledKey];
    desktop_availability_remote(enabled);
    return enabled || desktop_standby_disable();
}

void desktop_panel_stop(void) {
    @autoreleasepool {
        tail_stop();
        if (folder) [NSFileManager.defaultManager removeItemAtURL:folder error:nil];
        folder = nil;
    }
}

uint8_t desktop_panel_prepare(void) {
    @autoreleasepool {
        desktop_panel_stop();
        if (!desktop_panel_enabled()) return 0;
        NSURL *dir = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
        if (![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO
            attributes:@{NSFilePosixPermissions:@0700} error:nil]) return 0;
        folder = dir;
        return 1;
    }
}

int32_t desktop_tail_start(void) { return tail_begin(folder); }

uint8_t desktop_panel_offer(void) {
    @autoreleasepool {
        return folder && [NSFileManager.defaultManager fileExistsAtPath:[folder URLByAppendingPathComponent:@"offer"].path];
    }
}

// One versioned profile for this Mac. Blood validates every field on load.
static NSString *const StreamProfileKey = @"BloodRTCStreamProfileV1";

void desktop_panel_load_profile(uint8_t *bytes, size_t count) {
    @autoreleasepool {
        NSData *saved = [NSUserDefaults.standardUserDefaults dataForKey:StreamProfileKey];
        if (saved.length == count) [saved getBytes:bytes length:count];
    }
}

void desktop_panel_save_profile(const uint8_t *bytes, size_t count) {
    @autoreleasepool {
        [NSUserDefaults.standardUserDefaults setObject:[NSData dataWithBytes:bytes length:count]
            forKey:StreamProfileKey];
    }
}
