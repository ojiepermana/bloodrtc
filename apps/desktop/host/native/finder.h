#pragma once
#import <ApplicationServices/ApplicationServices.h>

// Coordinates are fractions of the captured display in Quartz points. Only
// Finder on this Mac supplies URLs. Never interpret wire data as a local path.
static CGDirectDisplayID finderDisplay;

static id finderAttribute(id element, NSString *key) {
    CFTypeRef value = NULL;
    if (!element || AXUIElementCopyAttributeValue((__bridge AXUIElementRef)element,
        (__bridge CFStringRef)key,&value) != kAXErrorSuccess) return nil;
    return CFBridgingRelease(value);
}

static NSURL *finderURL(id value) {
    if ([value isKindOfClass:NSString.class]) value = [NSURL URLWithString:value];
    if (![value isKindOfClass:NSURL.class] || ![value isFileURL] || [value host].length) return nil;
    return value;
}

static id finderElement(CGPoint fraction) {
    CGRect screen = CGDisplayBounds(finderDisplay);
    if (CGRectIsEmpty(screen) || !AXIsProcessTrusted()) return nil;
    CGPoint point = CGPointMake(screen.origin.x + fraction.x*screen.size.width,
                               screen.origin.y + fraction.y*screen.size.height);
    id system = CFBridgingRelease(AXUIElementCreateSystemWide());
    AXUIElementRef hit = NULL;
    if (AXUIElementCopyElementAtPosition((__bridge AXUIElementRef)system,point.x,point.y,&hit)) return nil;
    id node = CFBridgingRelease(hit);
    pid_t pid = 0;
    if (AXUIElementGetPid(hit,&pid) ||
        ![[NSRunningApplication runningApplicationWithProcessIdentifier:pid].bundleIdentifier
           isEqual:@"com.apple.finder"]) return nil;

    return node;
}

// Finder exposes icon selections as children and list selections as rows.
// Prefer the URL from the item or its name cell over a displayed filename.
static NSURL *finderSelectedURL(id node, NSURL *folder, int depth) {
    NSURL *url = finderURL(finderAttribute(node,@"AXURL"));
    if (url) return url;
    NSString *role = finderAttribute(node,@"AXRole");
    if ([role isEqual:@"AXRow"] && [finderAttribute(node,@"AXDisclosureLevel") intValue] > 0)
        folder = nil;
    if (depth && ([role isEqual:@"AXRow"] || [role isEqual:@"AXCell"] || [role isEqual:@"AXGroup"])) {
        NSArray *children = finderAttribute(node,@"AXChildren");
        for (id child in children) {
            url = finderSelectedURL(child,folder,depth-1);
            if (url) return url;
            if ([role isEqual:@"AXRow"]) break; // other columns contain metadata
        }
    }
    id name = finderAttribute(node,@"AXFilename") ?: finderAttribute(node,@"AXTitle");
    if (![name isKindOfClass:NSString.class] || ![name length]) name = finderAttribute(node,@"AXValue");
    if (!folder || ![name isKindOfClass:NSString.class] || !clipSafeName(name)) return nil;
    NSURL *candidate = [folder URLByAppendingPathComponent:name];
    return [NSFileManager.defaultManager fileExistsAtPath:candidate.path] ? candidate : nil;
}

static NSURL *finderHit(CGPoint fraction, BOOL source, NSArray<NSURL *> **selection) {
    NSArray *selected = nil;
    id node = finderElement(fraction);
    NSURL *folder = nil, *item = nil;
    NSString *name = nil;
    BOOL content = NO, onItem = NO, nested = NO;
    for (int depth=0; node && depth<20; depth++) {
        NSString *role = finderAttribute(node,@"AXRole");
        if ([role isEqual:@"AXWindow"]) {
            folder = finderURL(finderAttribute(node,@"AXDocument")) ?: finderURL(finderAttribute(node,@"AXURL"));
            break;
        }
        if ([role isEqual:@"AXToolbar"] || [role isEqual:@"AXButton"] ||
            [role isEqual:@"AXMenu"] || [role isEqual:@"AXApplication"]) return nil;
        if ([role isEqual:@"AXBrowser"] || [finderAttribute(node,@"AXSubrole") isEqual:@"AXSourceList"])
            nested = YES;
        if ([role isEqual:@"AXScrollArea"] || [role isEqual:@"AXList"] ||
            [role isEqual:@"AXOutline"] || [role isEqual:@"AXTable"] || [role isEqual:@"AXBrowser"]) content = YES;
        if (selection && !selected && (content || [role isEqual:@"AXGroup"])) {
            for (NSString *key in @[@"AXSelectedRows",@"AXSelectedChildren"]) {
                id list = finderAttribute(node,key);
                if ([list isKindOfClass:NSArray.class] && [list count] > 1) { selected = list; break; }
            }
        }
        if (!content) {
            item = item ?: finderURL(finderAttribute(node,@"AXURL"));
            // A list cell can expose the URL only on its name field.
            if ([role isEqual:@"AXRow"] && [finderAttribute(node,@"AXDisclosureLevel") intValue] > 0)
                nested = YES;
            if ([role isEqual:@"AXCell"] && !item) {
                NSArray *children = finderAttribute(node,@"AXChildren");
                for (id child in children) {
                    item = finderURL(finderAttribute(child,@"AXURL"));
                    if (item) break;
                }
            }
            if ([role isEqual:@"AXRow"] || [role isEqual:@"AXCell"] || [role isEqual:@"AXImage"] ||
                [role isEqual:@"AXStaticText"] || [role isEqual:@"AXTextField"] ||
                [role isEqual:@"AXIcon"] || ([role isEqual:@"AXGroup"] && (item || finderAttribute(node,@"AXTitle")))) {
                onItem = YES;
                id title = finderAttribute(node,@"AXFilename") ?: finderAttribute(node,@"AXTitle");
                if (![title isKindOfClass:NSString.class] || ![title length]) title = finderAttribute(node,@"AXValue");
                if (!name && [title isKindOfClass:NSString.class] && clipSafeName(title)) name = title;
            }
        }
        node = finderAttribute(node,@"AXParent");
    }
    // A column or expanded list can show entries from a different parent.
    // Require a real item URL in these cases, never guess from the window.
    if (!content || (nested && !item)) return nil;
    if (!item && folder && name) item = [folder URLByAppendingPathComponent:name];
    NSURL *url = (source || onItem || item) ? item : folder;
    struct stat info;
    if (!url || lstat(url.fileSystemRepresentation,&info)) return nil;
    if (source && (!clipSafeName(url.lastPathComponent) || !(S_ISREG(info.st_mode) || S_ISDIR(info.st_mode)))) return nil;
    if (!source && !S_ISDIR(info.st_mode)) return nil;
    if (selected.count) {
        NSMutableArray *roots = [NSMutableArray arrayWithObject:url];
        BOOL includesHit = NO;
        for (id entry in selected) {
            NSURL *other = finderSelectedURL(entry,nested ? nil : folder,3);
            if (!other) return nil;
            if ([other.path isEqual:url.path]) includesHit = YES;
            else [roots addObject:other];
        }
        if (includesHit) *selection = roots;
    }
    return url;
}
