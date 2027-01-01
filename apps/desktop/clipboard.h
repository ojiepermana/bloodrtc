#pragma once
#import <AppKit/AppKit.h>
#import "clipboard_tree.h"

// One active clipboard per process, owned by the selected, approved session.
// BloodRTC supplies ordered, reliable messages and handles SCTP fragmentation.
// [12, revision (big endian u32), UTF-8]. Viewer wins equal concurrent revisions.
static NSInteger clipChange;
static uint32_t clipRevision;
static BOOL clipActive;
static BOOL clipLocal;

// Binary clipboard v2: [13,revision,offset,total,kind,bytes] and [14,revision,next offset].
// Limit the ordered input channel to one outstanding piece so controls stay responsive.
static BOOL clipRich, clipFailed, clipFolders, clipCancelled;
static NSData *clipSending;
static NSMutableData *clipReceiving;
static uint32_t clipSent, clipTotal;
static uint8_t clipKind;
static NSTimeInterval clipDeadline;

static void clipResetTransfer(void) {
    clipTree = nil;
    clipCancelled = NO;
    clipSending = nil;
    clipReceiving = nil;
    clipFailed = NO;
    clipSent = clipTotal = 0;
}

static size_t clipNext(uint8_t *output, size_t capacity) {
    size_t n = MIN(ClipChunk,clipSending.length-clipSent);
    if (!n || capacity < n+14) return 0;
    output[0] = 13;
    clipWrite32(output+1,clipRevision);
    clipWrite32(output+5,clipSent);
    clipWrite32(output+9,(uint32_t)clipSending.length);
    output[13] = clipKind;
    memcpy(output+14,(const uint8_t *)clipSending.bytes+clipSent,n);
    clipSent += n;
    clipDeadline = NSProcessInfo.processInfo.systemUptime + 15;
    return n+14;
}

static BOOL clipAccept(uint32_t version, BOOL viewer) {
    return version && ((version > clipRevision && version-clipRevision == 1) ||
        (version == clipRevision && !viewer && clipLocal));
}

static size_t clipAbort(uint8_t *output, BOOL failed, BOOL notify) {
    BOOL started = clipTree && !clipTree->scanning;
    clipResetTransfer();
    clipCancelled = !failed;
    clipFailed = failed;
    if (!started || !notify) return 0;
    output[0] = 17;
    clipWrite32(output+1,clipRevision);
    output[5] = failed ? 1 : 0;
    return 6;
}

static uint64_t clipStatus(void) {
    if (clipTree) {
        if (clipTree->scanning) return 500;
        uint64_t percent = (uint64_t)(99.999 * ((double)clipTree->offset / clipTree->total));
        return (clipTree->sending ? 1000 : 2000) + percent;
    }
    return clipCancelled ? 4 : clipFailed ? 3 : clipSending ? 1 : clipReceiving ? 2 : 0;
}

static size_t clipScanPacket(uint8_t *output, size_t capacity) {
    if (!treeScan(clipTree)) return clipAbort(output,YES,NO);
    if (clipTree->scanning) return 0;
    size_t count = treeSend(clipTree,clipRevision+1,output,capacity);
    if (!count) return clipAbort(output,YES,NO);
    clipRevision++;
    clipLocal = YES;
    clipDeadline = NSProcessInfo.processInfo.systemUptime + 30;
    return count;
}

static size_t clipTreePacket(NSPasteboard *board, const uint8_t *input, size_t size,
                             uint8_t *output, size_t capacity, BOOL viewer) {
    if (size < 5 || capacity < 13) return 0;
    uint32_t version = clipRead32(input+1);
    if (input[0] == 17) {
        if (size == 6 && version == clipRevision && clipTree && !clipTree->scanning)
            return clipAbort(output,input[5] != 0,NO);
        return 0;
    }
    if (input[0] == 16) {
        if (size != 13 || !clipTree || !clipTree->sending || clipTree->scanning ||
            version != clipRevision || treeRead64(input+5) != clipTree->offset) return 0;
        if (clipTree->offset == clipTree->total) { clipResetTransfer(); return 0; }
        clipDeadline = NSProcessInfo.processInfo.systemUptime + 30;
        size_t count = treeSend(clipTree,version,output,capacity);
        return count ? count : clipAbort(output,YES,YES);
    }
    if (input[0] != 15 || size <= 21 || size > ClipChunk+21) return 0;
    uint64_t offset = treeRead64(input+5), total = treeRead64(input+13);
    if (!total || offset >= total) return 0;
    if (!offset) {
        if (!clipAccept(version,viewer)) return 0;
        clipResetTransfer();
        clipRevision = version;
        clipLocal = NO;
        clipTree = [ClipboardTree new];
        if (!treePrepare(clipTree,total)) return clipAbort(output,YES,YES);
    }
    if (version != clipRevision || !clipTree || clipTree->sending) return 0;
    if (clipTree->offset != offset || clipTree->total != total || board.changeCount != clipChange ||
        !treeReceive(clipTree,input+21,size-21)) return clipAbort(output,YES,YES);
    clipDeadline = NSProcessInfo.processInfo.systemUptime + 30;
    output[0] = 16;
    clipWrite32(output+1,version);
    treeWrite64(output+5,clipTree->offset);
    if (clipTree->offset == total) {
        if (!treePublish(clipTree,board,clipChange)) return clipAbort(output,YES,YES);
        clipChange = board.changeCount;
        clipResetTransfer();
    }
    return 13;
}

static size_t clipReceive(NSPasteboard *board, const uint8_t *input, size_t size,
                          uint8_t *output, size_t capacity, BOOL viewer) {
    if (size < 9 || capacity < 9) return 0;
    uint32_t version = clipRead32(input+1), offset = clipRead32(input+5);
    if (input[0] == 14) {
        if (size != 9 || !clipSending || version != clipRevision) return 0;
        if (offset == UINT32_MAX) { clipSending = nil; clipFailed = YES; return 0; }
        if (offset != clipSent) return 0;
        if (clipSent == clipSending.length) { clipSending = nil; return 0; }
        return clipNext(output,capacity);
    }
    if (input[0] != 13 || size <= 14 || size > 14+ClipChunk) return 0;
    uint32_t total = clipRead32(input+9);
    uint8_t kind = input[13];
    if (total > ClipLimit || offset >= total || size-14 > total-offset ||
        (kind != ClipPNG && kind != ClipFiles)) return 0;
    if (!offset) {
        if (!clipAccept(version,viewer)) return 0;
        clipResetTransfer();
        clipRevision = version;
        clipLocal = NO;
        clipKind = kind;
        clipTotal = total;
        clipReceiving = [NSMutableData data];
    }
    if (!clipReceiving || version != clipRevision || kind != clipKind ||
        total != clipTotal || offset != clipReceiving.length) return 0;
    clipDeadline = NSProcessInfo.processInfo.systemUptime + 15;
    [clipReceiving appendBytes:input+14 length:size-14];
    uint32_t next = (uint32_t)clipReceiving.length;
    if (next == total) {
        if (clipPublish(board,kind,clipReceiving,clipChange)) {
            clipChange = board.changeCount;
        } else {
            clipFailed = YES;
            next = UINT32_MAX;
        }
        clipReceiving = nil;
    }
    output[0] = 14;
    clipWrite32(output+1,version);
    clipWrite32(output+5,next);
    return 9;
}

static BOOL privateClipboard(NSPasteboard *board) {
    for (NSString *type in @[@"org.nspasteboard.ConcealedType", @"org.nspasteboard.TransientType",
                             @"org.nspasteboard.AutoGeneratedType", @"com.agilebits.onepassword"]) {
        if ([board.types containsObject:type]) return YES;
    }
    return NO;
}

static size_t syncClipboard(uint8_t action, const uint8_t *input, size_t size,
                            uint8_t *output, size_t capacity, BOOL viewer) {
    @autoreleasepool {
        if (action == 0) {
            clipResetTransfer();
            clipActive = NO;
            clipRevision = 0;
            return 0;
        }
        if (action == 6) return clipStatus();
        if (action == 7 && clipTree && capacity >= 6) return clipAbort(output,NO,YES);
        if (!clipActive && action != 1 && action != 5 && action != 8) return 0;
        NSPasteboard *board = NSPasteboard.generalPasteboard;
        NSInteger change = board.changeCount;
        if (action == 1 || action == 5 || action == 8) {
            clipResetTransfer();
            clipFolders = action == 8;
            clipRich = action == 5 || clipFolders;
            clipActive = YES;
            clipLocal = NO;
            clipRevision = 0;
            clipChange = change; // Never export items copied before consent.
        } else if (action == 2) {
            if (clipTree) {
                if (change != clipChange) return clipAbort(output,NO,YES);
                if (clipTree->scanning) return clipScanPacket(output,capacity);
                if (NSProcessInfo.processInfo.systemUptime >= clipDeadline) return clipAbort(output,YES,YES);
            }
            if ((clipSending || clipReceiving) && NSProcessInfo.processInfo.systemUptime >= clipDeadline) {
                clipResetTransfer();
                clipFailed = YES;
            }
            if (change == clipChange) return 0;
            // clearContents can precede the actual write under the same change count.
            if (!board.types.count) return 0;
            clipChange = change;
            if (privateClipboard(board) || clipRevision == UINT32_MAX) return 0;
            BOOL files = [board.types containsObject:NSPasteboardTypeFileURL];
            BOOL image = [board.types containsObject:NSPasteboardTypePNG] || [board.types containsObject:NSPasteboardTypeTIFF];
            if (files && clipFolders) {
                clipResetTransfer();
                if (!treeStart(board)) return clipAbort(output,YES,NO);
                return clipScanPacket(output,capacity);
            }
            if (files || (image && clipRich)) {
                if (!clipRich) return 0;
                NSData *data = files ? clipFileData(board) : clipImageData(board);
                if (board.changeCount != change) return 0;
                if (!data.length || data.length > ClipLimit) { clipFailed = YES; return 0; }
                clipResetTransfer();
                clipSending = data;
                clipKind = files ? ClipFiles : ClipPNG;
                clipLocal = YES;
                clipRevision++;
                return clipNext(output,capacity);
            }
            if (![board.types containsObject:NSPasteboardTypeString]) return 0;
            NSString *text = [board stringForType:NSPasteboardTypeString];
            if (!text.length || text.length > 65536 || change != board.changeCount) return 0;
            NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
            if (!data.length || data.length > 65536 || data.length + 5 > capacity ||
                memchr(data.bytes,0,data.length) || clipRevision == UINT32_MAX) return 0;
            clipResetTransfer();
            uint32_t version = htonl(++clipRevision);
            clipLocal = YES;
            output[0] = 12;
            memcpy(output+1,&version,4);
            memcpy(output+5,data.bytes,data.length);
            return data.length+5;
        } else if (action == 3) {
            if (clipFolders && size && input[0] >= 15 && input[0] <= 17)
                return clipTreePacket(board,input,size,output,capacity,viewer);
            if (clipRich && size && (input[0] == 13 || input[0] == 14))
                return clipReceive(board,input,size,output,capacity,viewer);
            if (size <= 5 || size > 65541 || input[0] != 12 || memchr(input+5,0,size-5)) return 0;
            uint32_t version;
            memcpy(&version,input+1,4);
            version = ntohl(version);
            if (!clipAccept(version,viewer)) return 0;
            NSString *text = [[NSString alloc] initWithBytes:input+5 length:size-5 encoding:NSUTF8StringEncoding];
            if (!text.length) return 0;
            clipResetTransfer();
            clipRevision = version;
            clipLocal = NO;
            // Preserve a newer local copy waiting for the next poll.
            if (board.changeCount != clipChange) return 0;
            [board clearContents];
            [board setString:text forType:NSPasteboardTypeString];
            clipChange = board.changeCount; // Suppress echo.
        } else if (action == 4) {
            clipChange = change; // Local-only app actions, such as copying a pairing code.
        }
        return 0;
    }
}
