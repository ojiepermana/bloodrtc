#pragma once
#import "clipboard_tree.h"
#import <QuartzCore/QuartzCore.h>
#include <stdio.h>

// Local Finder drags use their own pasteboard and transfer state. A remote
// offer only carries a byte budget until the recipient accepts it.
// Viewer -> Host: FinderTarget(x,y) then FinderOffer(total) for upload.
// For download: FinderQuery(x,y), FinderItem(type,name), FinderFetch, then
// Host approval and FinderOffer(total). Both reuse the ordered data/ack loop.
enum { DropOffer=18, DropAccept, DropData, DropAck, DropCancel,
       FinderQuery, FinderItem, FinderFetch, FinderTarget, FinderOffer };
enum { DropIdle, DropFailed, DropCancelled, DropSent, DropSaved,
       DropScanning, DropWaiting, DropIncoming, DropSending, DropReceiving,
       DropConfirmSend, DropResolving, DropDragging, DropAwaitOffer };

static ClipboardTree *dropTree;
static uint32_t dropID;
static int dropState;
static NSTimeInterval dropDeadline;
static NSArray<NSURL *> *dropSaved;

// One provider per top-level item, all bound to the same gesture. Finder
// may request writes in a different order and assign different final names.
@interface BloodPromise : NSFilePromiseProvider
@property(nonatomic,strong) NSURL *destination;
@property(nonatomic,copy) void (^finish)(NSError *);
@end
@implementation BloodPromise
@end

static BOOL finderMultiple;
static BOOL finderEnabled, dropViewer;
static CGPoint dropPoint;
static BOOL dropDirect, dropPointPending, dropFetchPending, dropAbort;
static NSEvent *dropPress;
static NSArray<BloodPromise *> *dropPromises;
static NSUInteger dropPending;
static NSData *dropSources;
static NSURL *dropFolder;
static struct stat dropIdentity;

static BOOL dropRemember(NSURL *url) {
    return url && !lstat(url.fileSystemRepresentation,&dropIdentity);
}

static BOOL dropUnchanged(NSURL *url) {
    struct stat st;
    return url && !lstat(url.fileSystemRepresentation,&st) &&
        st.st_dev == dropIdentity.st_dev && st.st_ino == dropIdentity.st_ino;
}

static void dropSet(int state) {
    dropState = state;
    if (state < DropScanning) {
        dropTree = nil;
        dropFolder = nil;
        dropPress = nil;
        dropSources = nil;
        dropDirect = dropPointPending = dropFetchPending = dropAbort = NO;
        NSArray *promises = dropPromises;
        dropPromises = nil;
        dropPending = 0;
        for (BloodPromise *promise in promises) {
            void (^finish)(NSError *) = promise.finish;
            promise.finish = nil;
            if (finish) finish(state == DropSaved ? nil : [NSError errorWithDomain:NSCocoaErrorDomain
                code:state == DropFailed ? NSFileWriteUnknownError : NSUserCancelledError userInfo:nil]);
        }
    }
    dropDeadline = NSProcessInfo.processInfo.systemUptime +
        (state == DropWaiting || state == DropIncoming || state == DropConfirmSend ? 60 : state == DropAwaitOffer ? 180 : 30);
}

@interface BloodFileDrop : NSView <NSDraggingDestination, NSDraggingSource, NSFilePromiseProviderDelegate>
@property(nonatomic,strong) NSEvent *candidate;
@end
static BloodFileDrop *dropTarget;

@implementation BloodFileDrop
- (BOOL)acceptsFirstResponder { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (NSView *)hitTest:(NSPoint)point {
    // Keep ordinary presses on Blood UI's Metal view, including the first
    // click when switching back from the other app.
    NSEventType type = NSApp.currentEvent.type;
    if (type == NSEventTypeLeftMouseDown && finderEnabled && dropViewer && !dropTree &&
        !(NSApp.currentEvent.modifierFlags & (NSEventModifierFlagControl | NSEventModifierFlagCommand |
            NSEventModifierFlagShift | NSEventModifierFlagOption))) return [super hitTest:point];
    if (type == NSEventTypeLeftMouseDown || type == NSEventTypeRightMouseDown ||
        type == NSEventTypeOtherMouseDown) return nil;
    return [super hitTest:point];
}
- (CGPoint)fraction:(NSPoint)location {
    NSPoint p = [self convertPoint:location fromView:nil];
    return CGPointMake(p.x/self.bounds.size.width,1-p.y/self.bounds.size.height);
}
- (void)mouseDown:(NSEvent *)event {
    // Forward the original press immediately so clicks, text selection and
    // dragging inside the remote screen retain their normal behavior.
    self.candidate = finderEnabled && dropViewer && !dropTree && event.clickCount == 1 ? event : nil;
    [self.superview mouseDown:event];
}
- (void)mouseDragged:(NSEvent *)event {
    if (self != dropTarget) return;
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    if (NSPointInRect(p,self.bounds)) {
        if (dropPress) dropAbort = YES;
        return;
    }
    if (!self.candidate || dropTree || !finderEnabled || !dropViewer) return;
    NSPoint start = self.candidate.locationInWindow;
    if (hypot(event.locationInWindow.x-start.x,event.locationInWindow.y-start.y) < 3) return;
    dropPoint = [self fraction:start];
    self.candidate = nil;
    dropPress = event;
    dropDirect = dropPointPending = YES;
    dropTree = [ClipboardTree new];
    dropID = arc4random_uniform(UINT32_MAX)+1;
    dropSet(DropResolving);
}
- (void)mouseUp:(NSEvent *)event {
    self.candidate = nil;
    if (dropPress) dropAbort = YES;
    [self.superview mouseUp:event];
}
- (NSDragOperation)draggingSession:(NSDraggingSession *)session sourceOperationMaskForDraggingContext:(NSDraggingContext)context {
    return context == NSDraggingContextOutsideApplication ? NSDragOperationCopy : NSDragOperationNone;
}
- (BOOL)ignoreModifierKeysForDraggingSession:(NSDraggingSession *)session { return YES; }
- (void)draggingSession:(NSDraggingSession *)session endedAtPoint:(NSPoint)p operation:(NSDragOperation)op {
    if (self == dropTarget && dropState == DropDragging && op == NSDragOperationNone) dropAbort = YES;
}
- (NSString *)filePromiseProvider:(NSFilePromiseProvider *)provider fileNameForType:(NSString *)type {
    return provider.userInfo;
}
- (void)filePromiseProvider:(NSFilePromiseProvider *)provider writePromiseToURL:(NSURL *)url
          completionHandler:(void (^)(NSError *))completion {
    BloodPromise *promise = (BloodPromise *)provider;
    if (dropState != DropDragging || ![dropPromises containsObject:promise] || promise.finish) {
        completion([NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]);
        return;
    }
    promise.finish = completion;
    NSURL *parent = url.URLByDeletingLastPathComponent;
    if (!url.isFileURL || !clipSafeName(url.lastPathComponent) ||
        (dropFolder ? !dropUnchanged(parent) : !dropRemember(parent)) || !S_ISDIR(dropIdentity.st_mode)) {
        dropAbort = YES;
        return;
    }
    dropFolder = parent;
    promise.destination = url;
    if (--dropPending == 0) {
        dropFetchPending = YES;
        dropSet(DropAwaitOffer);
    }
}
- (void)startPromise {
    NSPoint p = [self convertPoint:dropPress.locationInWindow fromView:nil];
    NSMutableArray *items = [NSMutableArray array];
    for (BloodPromise *promise in dropPromises) {
        NSDraggingItem *item = [[NSDraggingItem alloc] initWithPasteboardWriter:promise];
        NSImage *icon = [NSImage imageNamed:[promise.fileType isEqual:@"public.folder"] ?
                         NSImageNameFolder : NSImageNameMultipleDocuments];
        CGFloat d = MIN(items.count,4)*4;
        [item setDraggingFrame:NSMakeRect(p.x-20+d,p.y-20-d,40,40) contents:icon];
        [items addObject:item];
    }
    NSEvent *event = dropPress;
    dropPress = nil;
    NSDraggingSession *session = [self beginDraggingSessionWithItems:items event:event source:self];
    session.draggingFormation = NSDraggingFormationPile;
}
- (void)rightMouseDown:(NSEvent *)event { [self.superview rightMouseDown:event]; }
- (void)otherMouseDown:(NSEvent *)event { [self.superview otherMouseDown:event]; }
- (BOOL)canDrop:(id<NSDraggingInfo>)sender {
    return self == dropTarget && !self.hidden && !dropTree &&
        (sender.draggingSourceOperationMask & NSDragOperationCopy) &&
        [sender.draggingPasteboard.types containsObject:NSPasteboardTypeFileURL];
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
    if (![self canDrop:sender]) return NSDragOperationNone;
    self.layer.borderWidth = 3;
    self.layer.backgroundColor = [NSColor.controlAccentColor colorWithAlphaComponent:0.14].CGColor;
    return NSDragOperationCopy;
}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)sender {
    return [self canDrop:sender] ? NSDragOperationCopy : NSDragOperationNone;
}
- (void)draggingExited:(id<NSDraggingInfo>)sender {
    self.layer.borderWidth = 0;
    self.layer.backgroundColor = nil;
}
- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)sender { return [self canDrop:sender]; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
    [self draggingExited:sender];
    if (![self canDrop:sender]) return NO;
    dropTree = treeFromPasteboard(sender.draggingPasteboard);
    if (!dropTree) return NO;
    dropID = arc4random_uniform(UINT32_MAX) + 1;
    if (dropViewer && finderEnabled) {
        dropPoint = [self fraction:sender.draggingLocation];
        dropDirect = dropPointPending = YES;
    }
    dropSet(DropScanning);
    return YES;
}
- (void)draggingEnded:(id<NSDraggingInfo>)sender { [self draggingExited:sender]; }
@end

static void dropZone(NSString *title, CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
    if (w <= 0 || h <= 0) {
        if (dropPress) dropAbort = YES;
        [dropTarget removeFromSuperview];
        dropTarget = nil;
        return;
    }
    dropViewer = [title isEqual:@"Remote Desktop"];
    if (!dropTarget.window) {
        for (NSWindow *window in NSApp.windows) {
            if (![window.title isEqualToString:title]) continue;
            for (NSView *view in window.contentView.subviews) {
                if (![view conformsToProtocol:@protocol(NSTextInputClient)]) continue;
                // A child of the Blood surface keeps normal mouse routing in Blood UI.
                dropTarget = [[BloodFileDrop alloc] initWithFrame:NSZeroRect];
                dropTarget.wantsLayer = YES;
                dropTarget.layer.borderColor = NSColor.controlAccentColor.CGColor;
                dropTarget.layer.cornerRadius = 10;
                [dropTarget registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
                [view addSubview:dropTarget];
                break;
            }
            if (dropTarget) break;
        }
    }
    NSRect rect = NSMakeRect(x,y,w,h);
    if (dropTarget && !NSEqualRects(dropTarget.frame,rect)) dropTarget.frame = rect;
}

static NSURL *dropInbox(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *downloads = [fm URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *base = [treeCanonicalParent(downloads) URLByAppendingPathComponent:@"BloodRTC" isDirectory:YES];
    if (!base || (mkdir(base.fileSystemRepresentation,0700) && errno != EEXIST)) return nil;
    struct stat info;
    if (lstat(base.fileSystemRepresentation,&info) || !S_ISDIR(info.st_mode)) return nil;
    return base;
}

// Rename the complete staging directory on the same volume. Keep successful
// deliveries independent of session cleanup and never replace an existing item.
static BOOL dropPublish(void) {
    if (!dropTree->received.count || dropTree->remaining || dropTree->offset != dropTree->total) return NO;
    NSURL *stage = dropTree->directory;
    if (dropFolder) {
        if (!dropUnchanged(dropFolder)) return NO;
        NSArray<NSURL *> *items = dropTree->received;
        if (dropPromises && items.count != dropPromises.count) return NO;
        NSMutableArray<NSURL *> *targets = [NSMutableArray array];
        NSMutableData *identities = [NSMutableData dataWithLength:items.count*sizeof(struct stat)];
        struct stat *original = identities.mutableBytes;
        for (NSURL *item in items) {
            if (!clipSafeName(item.lastPathComponent) ||
                lstat(item.fileSystemRepresentation,&original[targets.count])) return NO;
            BloodPromise *promise = dropPromises[targets.count];
            if (promise && (!promise.destination || ![item.lastPathComponent isEqual:promise.userInfo] ||
                !!S_ISDIR(original[targets.count].st_mode) != [promise.fileType isEqual:@"public.folder"])) return NO;
            NSURL *target = promise.destination ?: [dropFolder URLByAppendingPathComponent:item.lastPathComponent];
            struct stat info;
            if (!lstat(target.fileSystemRepresentation,&info) || errno != ENOENT) return NO;
            [targets addObject:target];
        }
        for (NSUInteger i=0;i<items.count;i++) {
            if (renamex_np(items[i].fileSystemRepresentation,targets[i].fileSystemRepresentation,RENAME_EXCL)) {
                while (i>0) {
                    i--;
                    // Never move a replacement back into disposable staging.
                    struct stat current;
                    if (lstat(targets[i].fileSystemRepresentation,&current) ||
                        current.st_dev != original[i].st_dev || current.st_ino != original[i].st_ino) continue;
                    renamex_np(targets[i].fileSystemRepresentation,items[i].fileSystemRepresentation,RENAME_EXCL);
                }
                return NO;
            }
        }
        dropSaved = targets;
        return YES;
    }
    NSDateFormatter *format = [NSDateFormatter new];
    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    format.dateFormat = @"yyyy-MM-dd HH.mm.ss";
    NSString *name = [NSString stringWithFormat:@"BloodRTC %@ - %08x",[format stringFromDate:NSDate.date],dropID];
    NSURL *dest = [stage.URLByDeletingLastPathComponent URLByAppendingPathComponent:name isDirectory:YES];
    if (renamex_np(stage.fileSystemRepresentation,dest.fileSystemRepresentation,RENAME_EXCL)) return NO;
    dropTree->directory = nil;
    dropSaved = @[dest];
    return YES;
}

static size_t dropStop(uint8_t *out, BOOL failed) {
    BOOL notify = dropState >= DropWaiting || (dropDirect && !dropPointPending);
    dropSet(dropPress ? DropIdle : failed ? DropFailed : DropCancelled);
    if (!notify) return 0;
    out[0] = DropCancel;
    clipWrite32(out+1,dropID);
    out[5] = failed;
    return 6;
}

static size_t dropSend(uint8_t *out, size_t capacity) {
    size_t n = treeSend(dropTree,dropID,out,capacity);
    if (!n) return dropStop(out,YES);
    out[0] = DropData;
    dropSet(DropSending);
    return n;
}

static size_t dropReject(uint8_t *out, uint32_t identifier) {
    out[0] = DropCancel;
    clipWrite32(out+1,identifier);
    out[5] = 1;
    return 6;
}

static BOOL dropStage(void) {
    if (dropFolder && !dropUnchanged(dropFolder)) return NO;
    return treeStage(dropTree,dropTree->total,dropFolder ?: dropInbox(),@".partial-");
}

// FinderItem keeps the single-item encoding. Tag 2 carries repeated
// (kind, UTF-8 byte count, basename) records, never an absolute path.
#ifdef BLOOD_FINDER_HOST
static size_t dropDescribe(NSArray<NSURL *> *roots, uint8_t *out, size_t capacity) {
    NSMutableData *snapshots = [NSMutableData dataWithLength:roots.count*sizeof(struct stat)];
    struct stat *info = snapshots.mutableBytes;
    NSMutableSet *seen = [NSMutableSet set];
    size_t n = 6;
    out[0] = FinderItem;
    clipWrite32(out+1,dropID);
    out[5] = 2;
    for (NSUInteger i=0;i<roots.count;i++) {
        NSURL *url = roots[i];
        NSString *name = url.lastPathComponent;
        NSData *bytes = [name dataUsingEncoding:NSUTF8StringEncoding];
        if (!clipSafeName(name) || [seen containsObject:name] || !bytes.length ||
            n+bytes.length+2 > MIN(capacity,ClipChunk) ||
            lstat(url.fileSystemRepresentation,&info[i]) ||
            !(S_ISDIR(info[i].st_mode) || S_ISREG(info[i].st_mode))) return 0;
        [seen addObject:name];
        BOOL folder = S_ISDIR(info[i].st_mode);
        if (roots.count == 1) out[5] = folder;
        else { out[n++] = folder; out[n++] = (uint8_t)bytes.length; }
        memcpy(out+n,bytes.bytes,bytes.length);
        n += bytes.length;
    }
    dropSources = snapshots;
    return n;
}
#else
static BOOL dropReadPromises(const uint8_t *in, size_t n) {
    BOOL multiple = in[5] == 2;
    if (n > ClipChunk || (multiple && !finderMultiple)) return NO;
    NSMutableArray *promises = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    size_t pos = 6;
    while (pos < n) {
        if (multiple && n-pos < 2) return NO;
        uint8_t kind = multiple ? in[pos++] : in[5];
        size_t length = multiple ? in[pos++] : n-pos;
        if (kind > 1 || !length || length > n-pos) return NO;
        NSString *name = [[NSString alloc] initWithBytes:in+pos length:length encoding:NSUTF8StringEncoding];
        if (!clipSafeName(name) || [seen containsObject:name]) return NO;
        [seen addObject:name];
        BloodPromise *promise = [[BloodPromise alloc] initWithFileType:kind ? @"public.folder" : @"public.data"
            delegate:dropTarget];
        promise.userInfo = name;
        [promises addObject:promise];
        pos += length;
    }
    if (promises.count < (multiple ? 2 : 1)) return NO;
    dropPromises = promises;
    dropPending = promises.count;
    return YES;
}
#endif

static size_t dropPacket(const uint8_t *in, size_t n, uint8_t *out, size_t capacity) {
    if (n < 5) return 0;
    uint32_t identifier = clipRead32(in+1);
    if (!identifier) return 0;
#ifdef BLOOD_FINDER_HOST
    BOOL batch = in[0] == FinderQuery && n == 14 && in[13] == 1;
    if (batch || ((in[0] == FinderQuery || in[0] == FinderTarget) && n == 13)) {
        if (dropTree) return dropReject(out,identifier);
        BOOL source = in[0] == FinderQuery;
        CGPoint point = CGPointMake(clipRead32(in+5)/4294967296.,clipRead32(in+9)/4294967296.);
        NSArray<NSURL *> *selection = nil;
        NSURL *hit = finderHit(point,source,batch ? &selection : NULL);
        if (!dropRemember(hit)) return dropReject(out,identifier);
        dropTree = [ClipboardTree new];
        dropID = identifier;
        if (!source) {
            dropFolder = hit;
            dropSet(DropAwaitOffer);
            return 0;
        }
        dropDirect = YES;
        dropTree->roots = selection ?: @[hit];
        dropSet(DropDragging);
        size_t length = dropDescribe(dropTree->roots,out,capacity);
        return length ?: dropStop(out,YES);
    }
    if (in[0] == FinderFetch && n == 5 && dropState == DropDragging && identifier == dropID) {
        dropSet(DropConfirmSend);
        return 0;
    }
#else
    if (in[0] == FinderItem && n > 6 && dropState == DropResolving && identifier == dropID) {
        if (!dropTarget.window || !dropReadPromises(in,n)) return dropStop(out,YES);
        dropSet(DropDragging);
        return 0;
    }
#endif
    if ((in[0] == DropOffer || in[0] == FinderOffer) && n == 13 && treeRead64(in+5)) {
        // A rejected, lost or expired Finder target must never become an inbox delivery.
        if ((in[0] == FinderOffer) != (dropFolder != nil)) return dropReject(out,identifier);
        if (dropTree && (dropState != DropAwaitOffer || identifier != dropID)) return dropReject(out,identifier);
        if (!dropTree) dropTree = [ClipboardTree new];
        if (dropPromises) {
            dropTree->total = treeRead64(in+5);
            if (!dropStage()) return dropStop(out,YES);
            dropSet(DropReceiving);
            out[0] = DropAccept;
            clipWrite32(out+1,identifier);
            return 5;
        }
        dropTree->total = treeRead64(in+5);
        dropID = identifier;
        dropSet(DropIncoming);
        return 0;
    }
    if (!dropTree || identifier != dropID) return 0;
    if (in[0] == DropCancel && n == 6) {
        dropSet(dropPress ? DropIdle : in[5] ? DropFailed : DropCancelled);
    } else if (in[0] == DropAccept && n == 5 && dropState == DropWaiting) {
        return dropSend(out,capacity);
    } else if (in[0] == DropAck && n == 13 && dropState == DropSending &&
               treeRead64(in+5) == dropTree->offset) {
        if (dropTree->offset == dropTree->total) dropSet(DropSent);
        else return dropSend(out,capacity);
    } else if (in[0] == DropData && dropState == DropReceiving) {
        if (n <= 21 || n > ClipChunk+21 || treeRead64(in+5) != dropTree->offset ||
            treeRead64(in+13) != dropTree->total || !treeReceive(dropTree,in+21,n-21)) return dropStop(out,YES);
        out[0] = DropAck;
        clipWrite32(out+1,dropID);
        treeWrite64(out+5,dropTree->offset);
        if (dropTree->offset == dropTree->total) {
            if (!dropPublish()) return dropStop(out,YES);
            dropSet(DropSaved);
        } else dropSet(DropReceiving);
        return 13;
    }
    return 0;
}

// Low byte is the UI state. Upper bits carry percent, item count or offer KiB.
static uint64_t fileDrop(uint8_t action, const uint8_t *input, size_t size, uint8_t *out, size_t capacity) {
    @autoreleasepool {
        if (action == 0) {
            dropZone(nil,0,0,0,0);
            finderEnabled = finderMultiple = NO;
            dropSaved = nil;
            dropSet(DropIdle);
            return 0;
        }
        // Blood releases the remote drag before AppKit takes ownership.
        if (action == 10 && dropPress && dropPromises && !dropAbort && dropTarget.window) {
            [dropTarget startPromise];
            return 0;
        }
        if (action == 8 || action == 11) { finderEnabled = YES; finderMultiple = action == 11; return 0; }
        if (action == 9 && dropTree) {
            NSString *label = (dropFolder ?: dropTree->roots.firstObject).lastPathComponent;
            if (dropTree->roots.count > 1) label = [NSString stringWithFormat:@"%lu items including %@",
                (unsigned long)dropTree->roots.count,label];
            NSData *name = [label dataUsingEncoding:NSUTF8StringEncoding];
            if (!name.length || name.length > capacity) return 0;
            memcpy(out,name.bytes,name.length);
            return name.length;
        }
        if (action == 6) {
            uint64_t detail = 0;
            if (dropState == DropDragging || dropState == DropAwaitOffer) detail = dropPromises.count;
            if (dropState == DropIncoming) detail = 1+(dropTree->total-1)/1024;
            if (dropState == DropSending || dropState == DropReceiving)
                detail = (uint64_t)(99.999 * ((double)dropTree->offset/dropTree->total));
            return dropState | (detail<<8);
        }
        if (action == 7 && dropSaved) {
            [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:dropSaved];
            return 0;
        }
        if (capacity < 13) return 0;
        if (action == 5 && dropTree) return dropStop(out,NO);
        if (action == 4 && dropState == DropConfirmSend) {
            const struct stat *original = dropSources.bytes;
            if (!original || dropSources.length != dropTree->roots.count*sizeof(*original)) return dropStop(out,YES);
            for (NSUInteger i=0;i<dropTree->roots.count;i++) {
                struct stat now;
                if (lstat(dropTree->roots[i].fileSystemRepresentation,&now) ||
                    now.st_dev != original[i].st_dev || now.st_ino != original[i].st_ino) return dropStop(out,YES);
            }
            dropTree->sending = dropTree->scanning = YES;
            dropTree->entries = [NSMutableArray array];
            dropSet(DropScanning);
            return 0;
        }
        if (action == 4 && dropState == DropIncoming) {
            if (!dropStage()) return dropStop(out,YES);
            dropSet(DropReceiving);
            out[0] = DropAccept;
            clipWrite32(out+1,dropID);
            return 5;
        }
        if (action == 3) return dropPacket(input,size,out,capacity);
        if (action == 2 && !dropTree && dropState != DropIdle &&
            NSProcessInfo.processInfo.systemUptime >= dropDeadline) dropSet(DropIdle);
        if (action == 2 && dropTree) {
            if (dropAbort || (dropPress && (!(NSEvent.pressedMouseButtons & 1) || !dropTarget.window)))
                return dropStop(out,NO);
            if (dropPointPending) {
                dropPointPending = NO;
                out[0] = dropPress ? FinderQuery : FinderTarget;
                clipWrite32(out+1,dropID);
                clipWrite32(out+5,MIN(1,MAX(0,dropPoint.x))*UINT32_MAX);
                clipWrite32(out+9,MIN(1,MAX(0,dropPoint.y))*UINT32_MAX);
                if (dropPress && finderMultiple && capacity >= 14) { out[13] = 1; return 14; }
                return 13;
            }
            if (dropFetchPending) {
                dropFetchPending = NO;
                out[0] = FinderFetch;
                clipWrite32(out+1,dropID);
                return 5;
            }
            if (dropState == DropScanning) {
                if (!treeScan(dropTree)) return dropStop(out,YES);
                if (!dropTree->scanning) {
                    dropSet(DropWaiting);
                    out[0] = dropDirect ? FinderOffer : DropOffer;
                    clipWrite32(out+1,dropID);
                    treeWrite64(out+5,dropTree->total);
                    return 13;
                }
            } else if (NSProcessInfo.processInfo.systemUptime >= dropDeadline) return dropStop(out,YES);
        }
        return 0;
    }
}
