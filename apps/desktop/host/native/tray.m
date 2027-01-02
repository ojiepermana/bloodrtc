#define DESKTOP_ICON "../icons/Host.png"
#import "../../app_icon.h"
#import "tailnet.h"

// A transient popover keeps the Blood UI and WebRTC event pump running while
// the menu is open. Actions are consumed on that same thread in poll_panel.
enum { ShowHost = 1, ToggleRemote, StopSharing, QuitHost, DenyRequest, LinkBase = 16 };

@interface HostTray : NSObject
@property NSStatusItem *item;
@property NSPopover *menu;
@property NSString *state;
@property uint8_t status;
@property uint64_t action;
@property NSTextField *feedback;
@end

@implementation HostTray
- (NSBox *)separator {
    NSBox *line = [NSBox new];
    line.boxType = NSBoxSeparator;
    return line;
}

- (void)choose:(NSButton *)sender {
    self.action = sender.tag;
    if (sender.tag >= LinkBase) return;
    [self.menu close];
}

- (NSButton *)row:(NSString *)title icon:(NSString *)symbol action:(NSInteger)action {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:@selector(choose:)];
    button.tag = action;
    button.bezelStyle = NSBezelStyleAccessoryBarAction;
    button.showsBorderOnlyWhileMouseInside = YES;
    button.alignment = NSTextAlignmentLeft;
    button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    button.imagePosition = NSImageLeft;
    button.imageScaling = NSImageScaleProportionallyDown;
    button.font = [NSFont systemFontOfSize:13];
    [button.heightAnchor constraintEqualToConstant:28].active = YES;
    return button;
}

- (void)toggleMenu:(NSStatusBarButton *)sender {
    if (self.menu.shown) { [self.menu close]; return; }
    NSStackView *stack = [NSStackView new];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 2;
    stack.edgeInsets = NSEdgeInsetsMake(10, 8, 8, 8);
    NSTextField *title = [NSTextField labelWithString:@"Streamly Host"];
    title.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    [stack addArrangedSubview:title];
    self.feedback = [NSTextField labelWithString:self.state];
    self.feedback.font = [NSFont systemFontOfSize:12];
    self.feedback.textColor = NSColor.secondaryLabelColor;
    [stack addArrangedSubview:self.feedback];
    [stack setCustomSpacing:8 afterView:self.feedback];
    [stack addArrangedSubview:[self separator]];
    [stack addArrangedSubview:[self row:self.status == 2 ? @"Review Request…" : @"Show Host"
                                  icon:@"macwindow" action:ShowHost]];
    if (self.status == 2)
        [stack addArrangedSubview:[self row:@"Deny Request" icon:@"xmark.circle" action:DenyRequest]];
    if (self.status == 3)
        [stack addArrangedSubview:[self row:@"Stop Sharing" icon:@"stop.circle" action:StopSharing]];
    [stack addArrangedSubview:[self row:self.status ? @"Turn Remote Off" : @"Turn Remote On"
                                  icon:@"power" action:ToggleRemote]];
    if (self.status == 1) {
        BOOL first = YES;
        for (NSString *line in [networkRows() componentsSeparatedByString:@"\n"]) {
            NSArray *fields = [line componentsSeparatedByString:@"|"];
            if (fields.count != 3) continue;
            if (first) {
                [stack addArrangedSubview:[self separator]];
                NSTextField *label = [NSTextField labelWithString:@"Copy browser link"];
                label.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
                label.textColor = NSColor.secondaryLabelColor;
                [stack addArrangedSubview:label];
                first = NO;
            }
            NSString *name = [NSString stringWithFormat:@"%@  ·  %@",fields[1],fields[2]];
            [stack addArrangedSubview:[self row:name icon:@"doc.on.doc" action:LinkBase+[fields[0] longLongValue]]];
        }
    }
    [stack addArrangedSubview:[self separator]];
    [stack addArrangedSubview:[self row:@"Quit Streamly Host" icon:@"power.circle" action:QuitHost]];
    for (NSView *view in stack.arrangedSubviews) {
        [view.widthAnchor constraintEqualToConstant:256].active = YES;
    }
    [stack.widthAnchor constraintEqualToConstant:272].active = YES;
    NSViewController *controller = [NSViewController new];
    controller.view = stack;
    self.menu.contentViewController = controller;
    self.menu.contentSize = stack.fittingSize;
    [self.menu showRelativeToRect:sender.bounds ofView:sender preferredEdge:NSRectEdgeMinY];
}
@end

static HostTray *tray;

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char trayPNG[] = {
#embed "../../../icons/HostTray.png"
};
#pragma clang diagnostic pop

static NSImage *hostTrayImage(uint8_t status, NSString *state) {
    NSData *data = [NSData dataWithBytesNoCopy:(void *)trayPNG length:sizeof trayPNG freeWhenDone:NO];
    NSImage *mark = [[NSImage alloc] initWithData:data];
    NSImage *icon = [NSImage imageWithSize:NSMakeSize(22,18) flipped:NO drawingHandler:^BOOL(NSRect bounds) {
        [mark drawInRect:NSMakeRect(0,1.5,22,15) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                fraction:status == 0 || status == 4 ? 0.5 : 1.0];
        if (status == 2 || status == 3) {
            [[NSColor blackColor] setFill];
            NSBezierPath *badge = status == 2 ? [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(18,14,4,4)]
                                             : [NSBezierPath bezierPathWithRect:NSMakeRect(18,14,4,4)];
            [badge fill];
        }
        return YES;
    }];
    icon.template = YES;
    icon.accessibilityDescription = state;
    return icon;
}

uint8_t desktop_tray_install(void) {
    @autoreleasepool {
        tray = [HostTray new];
        tray.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        NSStatusBarButton *button = tray.item.button;
        if (!button) return 0;
        tray.menu = [NSPopover new];
        tray.menu.behavior = NSPopoverBehaviorTransient;
        tray.menu.animates = NO;
        button.target = tray;
        button.action = @selector(toggleMenu:);
        [button setAccessibilityLabel:@"Streamly Host menu"];
        return 1;
    }
}

void desktop_tray_status(uint8_t status) {
    @autoreleasepool {
        NSString *state = @"Ready";
        switch (status) {
            case 0: state = @"Remote off"; break;
            case 2: state = @"Access requested"; break;
            case 3: state = @"Sharing screen"; break;
            case 4: state = @"Offline"; break;
        }
        [tray.menu close];
        tray.status = status;
        tray.state = state;
        NSStatusBarButton *button = tray.item.button;
        button.image = hostTrayImage(status, state);
        button.title = button.image ? @"" : @"B";
        button.toolTip = [NSString stringWithFormat:@"Streamly Host — %@", state];
    }
}

uint64_t desktop_tray_action(void) {
    uint64_t action = tray.action;
    tray.action = 0;
    return action;
}

void desktop_tray_copied(uint8_t success) {
    tray.feedback.stringValue = success ? @"Link copied" : @"Could not copy link";
}

void desktop_tray_remove(void) {
    @autoreleasepool {
        [tray.menu close];
        if (tray.item) [NSStatusBar.systemStatusBar removeStatusItem:tray.item];
        tray = nil;
    }
}
