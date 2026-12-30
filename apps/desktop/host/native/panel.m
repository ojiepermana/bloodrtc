#import "tailnet.h"

// One local host per process. The Blood UI event loop owns these resources.
static NSString *const RemoteDisabledKey = @"BloodRTCHostRemoteDisabled";
static NSURL *folder;
static NSTask *session, *viewer;

static NSURL *viewerURL(void) {
    return [NSBundle.mainBundle.executableURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"rtcviewer"];
}

static NSString *shellQuote(NSString *path) {
    return [NSString stringWithFormat:@"'%@'", [path stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"]];
}

size_t desktop_panel_text(uint8_t command, uint8_t *dst, size_t capacity) {
    @autoreleasepool {
        NSString *value;
        if (command == 2) value = networkRows();
        else if (command) {
            if (!folder) return 0;
            NSString *path = viewerURL().path;
            NSString *binary = [NSFileManager.defaultManager isExecutableFileAtPath:path] ? shellQuote(path) : @"rtcviewer";
            value = [NSString stringWithFormat:@"%@ --desktop %@", binary, shellQuote(folder.path)];
        } else {
            value = NSHost.currentHost.localizedName ?: NSProcessInfo.processInfo.hostName;
        }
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

void desktop_panel_save(uint8_t enabled) {
    [NSUserDefaults.standardUserDefaults setBool:!enabled forKey:RemoteDisabledKey];
}

void desktop_panel_stop(void) {
    @autoreleasepool {
        tail_stop();
        if (session.running) [session terminate];
        if (viewer.running) [viewer terminate];
        session = viewer = nil;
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

uint8_t desktop_panel_launch(uint8_t isViewer) {
    @autoreleasepool {
        if (!folder || session || (isViewer && viewer) || !desktop_panel_enabled()) return 0;
        NSTask *task = [NSTask new];
        task.executableURL = isViewer ? viewerURL() : NSBundle.mainBundle.executableURL;
        NSString *ip = tail_address();
        if (ip && isViewer) return 0;
        task.arguments = ip ? @[browserUsesTailnet() ? @"--tailscale" : @"--lan", folder.path, ip] : @[@"--desktop", folder.path];
        if (![task launchAndReturnError:nil]) return 0;
        if (isViewer) { tail_stop(); viewer = task; }
        else session = task;
        return 1;
    }
}

uint8_t desktop_panel_offer(void) {
    @autoreleasepool {
        return folder && [NSFileManager.defaultManager fileExistsAtPath:[folder URLByAppendingPathComponent:@"offer"].path];
    }
}

// 0 pending, 1 successful exit, -1 failed exit. Leave a completed Viewer
// open for the user to inspect, as in the standalone desktop workflow.
int32_t desktop_panel_result(uint8_t isViewer) {
    @autoreleasepool {
        NSTask *task = isViewer ? viewer : session;
        if (!task || task.running) return 0;
        if (!isViewer) viewer = nil;
        return task.terminationStatus == 0 ? 1 : -1;
    }
}
