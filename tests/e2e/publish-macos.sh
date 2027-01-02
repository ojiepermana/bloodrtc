#!/bin/sh
# Real Launch Services and AppKit, with a private build tree, home and role.
set -eu
umask 077
unset STREAMLY_REBUILD_FROM
cd "$(dirname "$0")/../.."
test "$(uname -s)" = Darwin
work=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-publish.XXXXXXXX")
work=$(cd "$work" && pwd -P)
id="local.streamly.fixture$(uuidgen | tr -d '-' | tr A-F a-f)"
lock="/Users/Shared/.$id.lock"
cleanup() {
    if [ -s "$work/report" ]; then
        read -r pid _ <"$work/report"
        case "$(ps -p "$pid" -o comm= || true)" in
            "$work"/*|"${work#/private}"/*) kill "$pid" 2>/dev/null || true ;;
        esac
    fi
    rm -f "$lock"
    rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' INT HUP TERM
swiftc scripts/publish-macos.swift -o "$work/publish"
cd "$work"
mkdir .blood release home
name="Publish Probe ${id##*.}.app"
target="$work/.blood/$name"
installed="$work/home/Development/apps/$name"

cc -Wall -Werror -fobjc-arc -framework AppKit -x objective-c -o probe - <<'OBJC'
#import <AppKit/AppKit.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *snapshot(pid_t pid) {
    char temporary[PATH_MAX];
    size_t size = confstr(_CS_DARWIN_USER_TEMP_DIR, temporary, sizeof temporary);
    if (!size || size > sizeof temporary) return nil;
    NSString *marker = [[NSString stringWithUTF8String:temporary] stringByAppendingPathComponent:
        [NSString stringWithFormat:@"local.streamly.rebuild.%d", pid]];
    struct stat st;
    if (lstat(marker.fileSystemRepresentation, &st) || !S_ISDIR(st.st_mode) ||
        st.st_uid != geteuid() || (st.st_mode & 0077)) return nil;
    return [marker stringByAppendingPathComponent:@"viewer.json"];
}

int main(void) {
    @autoreleasepool {
        NSBundle *app = NSBundle.mainBundle;
        NSString *path = [NSString stringWithFormat:@"/Users/Shared/.%@.lock", app.bundleIdentifier];
        int fd = open(path.fileSystemRepresentation, O_RDONLY | O_CREAT | O_NOFOLLOW, 0444);
        if (fd < 0 || flock(fd, LOCK_EX | LOCK_NB)) return 1;
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        NSInteger version = [app.infoDictionary[@"CFBundleVersion"] integerValue];
        NSString *role = app.bundleIdentifier;
        [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationWillTerminateNotification
            object:NSApp queue:nil usingBlock:^(NSNotification *note) {
                NSString *file = snapshot(getpid());
                if (!file) return;
                NSData *data = [NSJSONSerialization dataWithJSONObject:
                    @{@"role":role, @"pid":@(getpid()), @"version":@(version)} options:0 error:nil];
                if (![data writeToFile:file atomically:YES]) exit(3);
            }];
        NSString *previous = NSProcessInfo.processInfo.environment[@"STREAMLY_REBUILD_FROM"];
        if (version == 1 && previous) return 4;
        if (version > 1) {
            pid_t from = previous.intValue;
            if (from <= 0 || from == getpid()) return 5;
            // The publisher must wait for consumption even after the GUI owns the lock.
            usleep(300000);
            NSString *file = snapshot(from);
            NSData *data = file ? [NSData dataWithContentsOfFile:file] : nil;
            id payload = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (![payload isEqual:@{@"role":role, @"pid":@(from), @"version":@(version-1)}] ||
                unlink(file.fileSystemRepresentation)) return 6;
        }
        NSString *report = [NSString stringWithFormat:@"%d %ld %d %@\n", getpid(), (long)version,
            previous.intValue, app.bundlePath.stringByResolvingSymlinksInPath];
        if (![report writeToFile:app.infoDictionary[@"Report"] atomically:YES
                       encoding:NSUTF8StringEncoding error:nil]) return 2;
        [NSApp run];
    }
}
OBJC

stage() {
    source="$work/stage-$1/$name"
    mkdir -p "$source/Contents/MacOS"
    cp probe "$source/Contents/MacOS/probe"
    cat >"$source/Contents/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleVersion</key><string>$1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>probe</string>
<key>LSUIElement</key><true/>
<key>LSMultipleInstancesProhibited</key><true/>
<key>Report</key><string>$work/report</string>
</dict></plist>
PLIST
    codesign --force --sign - "$source"
}

run_publisher() {
    HOME="$work/home" CFFIXED_USER_HOME="$work/home" STREAMLY_BUILD_ONLY="${2:-0}" ./publish "$source" "$1"
}

publish() {
    stage "$1"
    run_publisher "$2" "${3:-0}"
    test "$(plutil -extract CFBundleVersion raw "$2/Contents/Info.plist")" = "$1"
}

running() {
    for attempt in $(seq 1 100); do
        if [ -s report ] && read -r pid version previous path < report &&
           [ "$version" = "$1" ] && [ "$previous" = "$3" ] &&
           [ "$path" -ef "$2" ] && kill -0 "$pid" 2>/dev/null; then
            return 0
        fi
        sleep .05
    done
    echo "Expected running build $1 from $2" >&2
    cat report >&2
    exit 1
}

publish 1 "$target"
diff -qr "$target" "$installed"
test ! -e report
open -g "$target"
running 1 "$target" 0
first=$pid
publish 2 "$target"
running 2 "$installed" "$first"
test ! -e "$(getconf DARWIN_USER_TEMP_DIR)/local.streamly.rebuild.$first"
test "$pid" != "$first"
if kill -0 "$first" 2>/dev/null; then exit 1; fi
diff -qr "$target" "$installed"
second=$pid
publish 3 "$target"
running 3 "$installed" "$second"
test ! -e "$(getconf DARWIN_USER_TEMP_DIR)/local.streamly.rebuild.$second"
test "$pid" != "$second"
third=$pid

# A failed signature check must leave both copies and the active GUI intact.
stage 4
plutil -replace CFBundleVersion -string 999 "$source/Contents/Info.plist"
if run_publisher "$target" >failure.log 2>&1; then exit 1; fi
grep -q codesign failure.log
test "$(plutil -extract CFBundleVersion raw "$target/Contents/Info.plist")" = 3
diff -qr "$target" "$installed"
publish 5 "$target" 1
publish 6 "$work/release/$name"
running 3 "$installed" "$second"
test "$pid" = "$third"
test "$(plutil -extract CFBundleVersion raw "$installed/Contents/Info.plist")" = 3
echo 'PASS macOS development restarts, two one-use handoffs, closed app, invalid signature, build-only and release isolation'
