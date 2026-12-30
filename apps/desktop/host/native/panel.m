#import <AppKit/AppKit.h>

// The panel never captures the screen. A separate, short-lived --desktop
// process owns each RTC session and its test window.
static NSColor *ink(unsigned rgb) {
    return [NSColor colorWithSRGBRed:(rgb >> 16) / 255.0 green:((rgb >> 8) & 255) / 255.0
                               blue:(rgb & 255) / 255.0 alpha:1];
}

@interface MacPreview : NSView
@end

@implementation MacPreview
- (void)drawRect:(NSRect)dirty {
    [ink(0xabb2c3) setFill];
    NSRectFill(NSMakeRect(78, 5, 24, 21));
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(65, 2, 50, 5) xRadius:2 yRadius:2] fill];
    [ink(0x202534) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(2, 20, 176, 110) xRadius:9 yRadius:9] fill];
    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(7, 25, 166, 100) xRadius:5 yRadius:5] addClip];
    NSGradient *sky = [[NSGradient alloc] initWithColors:@[ink(0xffbd96), ink(0xec86ae), ink(0x7264d4), ink(0x34458f)]];
    [sky drawInRect:NSMakeRect(7, 49, 166, 76) angle:90];
    [ink(0xffe6bf) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(108, 64, 29, 29)] fill];
    const CGFloat ridges[][9] = {
        {62, 72, 64, 77, 65, 63, 72, 69, 86},
        {90, 83, 72, 66, 56, 57, 60, 70, 69},
        {57, 61, 54, 46, 49, 56, 54, 60, 65},
        {52, 48, 39, 42, 37, 41, 50, 47, 58}
    };
    const unsigned colors[] = {0xab609b, 0x724e9a, 0x453d83, 0x222d60};
    for (int i = 0; i < 4; i++) {
        NSBezierPath *hill = [NSBezierPath bezierPath];
        [hill moveToPoint:NSMakePoint(6, 24)];
        for (int j = 0; j < 9; j++) [hill lineToPoint:NSMakePoint(6 + 21*j, ridges[i][j])];
        [hill lineToPoint:NSMakePoint(174, 24)];
        [ink(colors[i]) setFill];
        [hill fill];
    }
    [NSGraphicsContext restoreGraphicsState];
}
@end

static NSTextField *label(NSView *parent, NSString *text, NSRect frame, CGFloat size, NSFontWeight weight) {
    NSTextField *field = [NSTextField labelWithString:text];
    field.frame = frame;
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.textColor = ink(0x222636);
    field.alignment = NSTextAlignmentCenter;
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    [parent addSubview:field];
    return field;
}

static void surface(NSView *view, unsigned color, CGFloat radius) {
    view.wantsLayer = YES;
    view.layer.backgroundColor = ink(color).CGColor;
    view.layer.cornerRadius = radius;
}

static NSString *const RemoteDisabledKey = @"BloodRTCHostRemoteDisabled";

@interface HostPanel : NSObject <NSWindowDelegate>
@property NSWindow *window;
@property NSTextField *status, *detail;
@property NSButton *open, *commandButton;
@property NSSwitch *remoteSwitch;
@property NSTimer *timer;
@property NSURL *folder, *viewerURL;
@property NSTask *session, *viewer;
@end

@implementation HostPanel
- (void)show {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 436, 490)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.delegate = self;
    self.window.releasedWhenClosed = NO;
    self.window.title = @"BloodRTC Host";
    self.window.titlebarAppearsTransparent = YES;
    self.window.backgroundColor = ink(0xf3f4f8);
    self.window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
    NSTitlebarAccessoryViewController *accessory = [NSTitlebarAccessoryViewController new];
    accessory.layoutAttribute = NSLayoutAttributeRight;
    accessory.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 112, 28)];
    label(accessory.view, @"Remote", NSMakeRect(0, 5, 58, 18), 12, NSFontWeightMedium);
    self.remoteSwitch = [[NSSwitch alloc] initWithFrame:NSMakeRect(61, 3, 38, 22)];
    self.remoteSwitch.controlSize = NSControlSizeSmall;
    self.remoteSwitch.accessibilityLabel = @"Remote access";
    self.remoteSwitch.toolTip = @"Allow Viewer connections on this Mac";
    self.remoteSwitch.target = self;
    self.remoteSwitch.action = @selector(toggleRemote:);
    self.remoteSwitch.state = [NSUserDefaults.standardUserDefaults boolForKey:RemoteDisabledKey]
        ? NSControlStateValueOff : NSControlStateValueOn;
    [accessory.view addSubview:self.remoteSwitch];
    [self.window addTitlebarAccessoryViewController:accessory];

    NSView *root = self.window.contentView;
    surface(root, 0xf3f4f8, 0);
    NSTextField *heading = label(root, @"Share This Mac", NSMakeRect(24, 433, 270, 32), 24, NSFontWeightBold);
    heading.alignment = NSTextAlignmentLeft;
    self.status = label(root, @"", NSMakeRect(310, 436, 100, 23), 13, NSFontWeightSemibold);
    self.status.alignment = NSTextAlignmentRight;

    NSView *card = [[NSView alloc] initWithFrame:NSMakeRect(22, 80, 392, 337)];
    surface(card, 0xffffff, 18);
    [root addSubview:card];
    [card addSubview:[[MacPreview alloc] initWithFrame:NSMakeRect(106, 183, 180, 132)]];
    NSString *name = NSHost.currentHost.localizedName ?: NSProcessInfo.processInfo.hostName;
    label(card, name, NSMakeRect(18, 141, 356, 28), 20, NSFontWeightSemibold);
    self.detail = label(card, @"", NSMakeRect(8, 113, 376, 23), 13, NSFontWeightRegular);
    self.detail.textColor = ink(0x606879);

    self.open = [NSButton buttonWithTitle:@"Open Viewer" target:self action:@selector(openViewer:)];
    self.open.frame = NSMakeRect(26, 65, 340, 41);
    self.open.bezelStyle = NSBezelStyleRegularSquare;
    self.open.bordered = NO;
    surface(self.open, 0x435fe5, 10);
    self.open.attributedTitle = [[NSAttributedString alloc] initWithString:@"Open Viewer" attributes:@{
        NSForegroundColorAttributeName:NSColor.whiteColor,
        NSFontAttributeName:[NSFont systemFontOfSize:15 weight:NSFontWeightSemibold]}];
    [card addSubview:self.open];
    self.commandButton = [NSButton buttonWithTitle:@"Copy Viewer Command" target:self action:@selector(copyViewer:)];
    self.commandButton.bordered = NO;
    self.commandButton.contentTintColor = ink(0x435acb);
    self.commandButton.image = [NSImage imageWithSystemSymbolName:@"doc.on.doc" accessibilityDescription:nil];
    self.commandButton.imagePosition = NSImageLeft;
    self.commandButton.frame = NSMakeRect(101, 18, 190, 32);
    [card addSubview:self.commandButton];

    NSImageView *icon = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"lock.shield" accessibilityDescription:nil]];
    icon.frame = NSMakeRect(29, 27, 26, 26);
    icon.contentTintColor = ink(0x626e85);
    [root addSubview:icon];
    label(root, @"Local only", NSMakeRect(66, 39, 190, 20), 13, NSFontWeightSemibold).alignment = NSTextAlignmentLeft;
    NSTextField *note = label(root, @"Only the test window is shared.", NSMakeRect(66, 19, 252, 20), 12, NSFontWeightRegular);
    note.alignment = NSTextAlignmentLeft;
    note.textColor = ink(0x606879);
    NSTextField *ip = label(root, @"127.0.0.1", NSMakeRect(303, 29, 105, 21), 13, NSFontWeightRegular);
    ip.font = [NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightMedium];
    ip.alignment = NSTextAlignmentRight;

    self.viewerURL = [NSBundle.mainBundle.executableURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"rtcviewer"];
    [self applyRemoteState];
    [self.window center];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)clearFolder {
    if (self.folder) [NSFileManager.defaultManager removeItemAtURL:self.folder error:nil];
    self.folder = nil;
}

- (void)toggleRemote:(NSSwitch *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.state == NSControlStateValueOff forKey:RemoteDisabledKey];
    [self applyRemoteState];
}

- (void)stopRemote {
    [self.timer invalidate];
    self.timer = nil;
    if (self.session.running) [self.session terminate];
    if (self.viewer.running) [self.viewer terminate];
    self.session = nil;
    self.viewer = nil;
    [self clearFolder];
}

- (void)setActionsEnabled:(BOOL)enabled {
    self.open.enabled = self.commandButton.enabled = enabled;
    self.open.alphaValue = enabled ? 1 : 0.5;
}

- (void)applyRemoteState {
    if (self.remoteSwitch.state == NSControlStateValueOn) {
        [self prepare];
        self.timer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(poll:) userInfo:nil repeats:YES];
        return;
    }
    [self stopRemote];
    self.status.stringValue = @"●  Off";
    self.status.textColor = ink(0x606879);
    self.detail.stringValue = @"Turn on Remote to allow Viewer connections.";
    self.commandButton.title = @"Copy Viewer Command";
    [self setActionsEnabled:NO];
}

- (void)prepare {
    [self clearFolder];
    self.folder = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
    BOOL ready = [NSFileManager.defaultManager createDirectoryAtURL:self.folder withIntermediateDirectories:NO
        attributes:@{NSFilePosixPermissions:@0700} error:nil];
    if (!ready) self.folder = nil;
    self.status.stringValue = ready ? @"●  Ready" : @"●  Offline";
    self.status.textColor = ink(ready ? 0x138358 : 0xb04040);
    self.detail.stringValue = ready ? @"Waiting for a Viewer on this Mac" : @"Could not create a private session folder";
    [self setActionsEnabled:ready];
    self.commandButton.title = @"Copy Viewer Command";
}

- (NSTask *)launch:(NSURL *)binary {
    NSTask *task = [NSTask new];
    task.executableURL = binary;
    task.arguments = @[@"--desktop", self.folder.path];
    return [task launchAndReturnError:nil] ? task : nil;
}

- (void)openViewer:(id)sender {
    if (self.session || !self.folder || self.viewer.running) return;
    self.viewer = [self launch:self.viewerURL];
    if (!self.viewer) {
        self.detail.stringValue = @"Install rtcviewer beside the Host to open it here.";
        return;
    }
    [self setActionsEnabled:NO];
    self.detail.stringValue = @"Opening Viewer…";
}

static NSString *shellQuote(NSString *path) {
    return [NSString stringWithFormat:@"'%@'", [path stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"]];
}

- (void)copyViewer:(id)sender {
    if (!self.commandButton.enabled || !self.folder) return;
    NSString *binary = [NSFileManager.defaultManager isExecutableFileAtPath:self.viewerURL.path]
        ? shellQuote(self.viewerURL.path) : @"rtcviewer";
    NSString *command = [NSString stringWithFormat:@"%@ --desktop %@", binary, shellQuote(self.folder.path)];
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setString:command forType:NSPasteboardTypeString];
    self.commandButton.title = @"Copied ✓";
}

- (void)poll:(NSTimer *)timer {
    if (timer != self.timer || !self.folder) return;
    if (self.session) {
        if (self.session.running) return;
        BOOL ok = self.session.terminationStatus == 0;
        self.session = nil;
        self.viewer = nil;
        [self prepare];
        if (self.folder) self.detail.stringValue = ok ? @"Session complete. Ready for another Viewer." : @"Session ended. Check screen recording access.";
        return;
    }
    if ([NSFileManager.defaultManager fileExistsAtPath:[self.folder URLByAppendingPathComponent:@"offer"].path]) {
        self.session = [self launch:NSBundle.mainBundle.executableURL];
        if (!self.session) {
            [self prepare];
            self.detail.stringValue = @"Could not start the desktop session.";
            return;
        }
        self.status.stringValue = @"●  In session";
        self.status.textColor = ink(0x435fe5);
        self.detail.stringValue = @"Choose 17 or 42 in the Viewer";
        [self setActionsEnabled:NO];
    } else if (self.viewer && !self.viewer.running) {
        self.viewer = nil;
        [self prepare];
        self.detail.stringValue = @"Viewer closed before connecting.";
    }
}

- (void)windowWillClose:(NSNotification *)note {
    [NSApp terminate:nil];
}

- (void)shutdown:(NSNotification *)note {
    [self stopRemote];
}
@end

int32_t desktop_panel(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSMenu *menu = [NSMenu new];
        NSMenu *app = [NSMenu new];
        [app addItemWithTitle:@"Quit BloodRTC Host" action:@selector(terminate:) keyEquivalent:@"q"];
        NSMenuItem *item = [NSMenuItem new];
        item.submenu = app;
        [menu addItem:item];
        NSApp.mainMenu = menu;
        HostPanel *panel = [HostPanel new];
        [NSNotificationCenter.defaultCenter addObserver:panel selector:@selector(shutdown:)
            name:NSApplicationWillTerminateNotification object:NSApp];
        [panel show];
        [NSApp run];
    }
    return 0;
}
