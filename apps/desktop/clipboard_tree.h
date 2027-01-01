#pragma once
#import "clipboard_media.h"

// Clipboard v3. One outstanding packet per revision. Each entry costs one progress
// unit in addition to its byte length, so empty folders and files also advance.
// 15: revision/u32, offset/u64, total/u64, entry or continuation bytes.
// 16: revision/u32, next offset/u64. 17: revision/u32, reason (0 cancel, 1 error).
static uint64_t treeRead64(const uint8_t *p) {
    return ((uint64_t)clipRead32(p)<<32) | clipRead32(p+4);
}
static void treeWrite64(uint8_t *p, uint64_t value) {
    clipWrite32(p,(uint32_t)(value>>32));
    clipWrite32(p+4,(uint32_t)value);
}

@interface ClipboardEntry : NSObject {
@public
    NSURL *url;
    NSData *name;
    struct stat info;
}
@end
@implementation ClipboardEntry
@end

@interface ClipboardTree : NSObject {
@public
    BOOL sending, scanning;
    uint64_t total, offset, remaining;
    int fd;
    NSMutableArray<ClipboardEntry *> *entries;
    NSArray<NSURL *> *roots;
    NSUInteger rootIndex, next;
    NSDirectoryEnumerator<NSURL *> *children;
    NSURL *root, *directory;
    NSMutableArray<NSURL *> *received;
    BOOL scanError;
}
@end

@implementation ClipboardTree
- (instancetype)init {
    if ((self = [super init])) fd = -1;
    return self;
}
- (void)dealloc {
    if (fd >= 0) close(fd);
    if (directory) [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];
}
@end

static ClipboardTree *clipTree;

static BOOL treeName(NSString *part) {
    return part.length && ![part isEqual:@"."] && ![part isEqual:@".."] &&
        ![part containsString:@":"] && ![part containsString:@"\\"] &&
        [part rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound &&
        [part lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 255;
}

static NSURL *treeCanonicalParent(NSURL *url) {
    char resolved[PATH_MAX];
    if (!realpath(url.fileSystemRepresentation,resolved)) return nil;
    return [NSURL fileURLWithFileSystemRepresentation:resolved isDirectory:YES relativeToURL:nil];
}

static ClipboardTree *treeFromPasteboard(NSPasteboard *board) {
    NSArray *urls = [board readObjectsForClasses:@[NSURL.class]
        options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
    if (!urls.count || urls.count != board.pasteboardItems.count) return nil;
    ClipboardTree *tree = [ClipboardTree new];
    tree->sending = tree->scanning = YES;
    tree->roots = urls;
    tree->entries = [NSMutableArray array];
    return tree;
}

static BOOL treeStart(NSPasteboard *board) {
    clipTree = treeFromPasteboard(board);
    return clipTree != nil;
}

// Yield between batches so large directory scans can be cancelled from the UI.
static BOOL treeScan(ClipboardTree *t) {
    for (int i=0; i<128; i++) {
        NSURL *url = [t->children nextObject];
        if (t->scanError) return NO;
        BOOL top = !url;
        if (top) {
            t->children = nil;
            if (t->rootIndex == t->roots.count) {
                t->scanning = NO;
                return t->total != 0;
            }
            NSURL *selected = t->roots[t->rootIndex++];
            if (!selected.isFileURL || !clipSafeName(selected.lastPathComponent)) return NO;
            // Resolve system aliases such as /var only above the selected root.
            NSURL *parent = treeCanonicalParent(selected.URLByDeletingLastPathComponent);
            if (!parent) return NO;
            t->root = url = [parent URLByAppendingPathComponent:selected.lastPathComponent];
        }
        ClipboardEntry *item = [ClipboardEntry new];
        if (lstat(url.fileSystemRepresentation,&item->info) || !treeName(url.lastPathComponent)) return NO;
        BOOL folder = S_ISDIR(item->info.st_mode);
        if (!folder && !S_ISREG(item->info.st_mode)) return NO;
        NSString *relative = t->root.lastPathComponent;
        if (!top) {
            NSString *prefix = [t->root.path stringByAppendingString:@"/"];
            if (![url.path hasPrefix:prefix]) return NO;
            relative = [relative stringByAppendingPathComponent:[url.path substringFromIndex:prefix.length]];
        } else if (folder) {
            __weak ClipboardTree *owner = t;
            t->children = [NSFileManager.defaultManager enumeratorAtURL:url includingPropertiesForKeys:nil
                options:0 errorHandler:^BOOL(NSURL *path, NSError *error) {
                    ClipboardTree *current = owner;
                    if (current) current->scanError = YES;
                    return NO;
                }];
            if (!t->children) return NO;
        }
        item->name = [relative dataUsingEncoding:NSUTF8StringEncoding];
        item->url = url;
        uint64_t bytes = folder ? 0 : item->info.st_size;
        if (!item->name.length || item->name.length >= PATH_MAX || bytes >= UINT64_MAX-t->total) return NO;
        t->total += bytes+1;
        [t->entries addObject:item];
    }
    return YES;
}

static BOOL treeCloseFile(ClipboardTree *t) {
    int fd = t->fd;
    t->fd = -1;
    return fd < 0 || close(fd) == 0;
}

static size_t treeSend(ClipboardTree *t, uint32_t version, uint8_t *out, size_t capacity) {
    if (capacity < ClipChunk+21) return 0;
    out[0] = 15;
    clipWrite32(out+1,version);
    treeWrite64(out+5,t->offset);
    treeWrite64(out+13,t->total);
    size_t n = 21;
    if (!t->remaining) {
        if (t->next >= t->entries.count) return 0;
        ClipboardEntry *item = t->entries[t->next++];
        BOOL dir = S_ISDIR(item->info.st_mode);
        if (!dir) {
            t->fd = open(item->url.fileSystemRepresentation,O_RDONLY|O_NOFOLLOW_ANY|O_NONBLOCK|O_CLOEXEC);
            struct stat st;
            if (t->fd < 0 || fstat(t->fd,&st) || !S_ISREG(st.st_mode) ||
                st.st_dev != item->info.st_dev || st.st_ino != item->info.st_ino ||
                st.st_size != item->info.st_size) return 0;
            t->remaining = st.st_size;
        }
        out[n++] = dir ? 1 : 0;
        treeWrite64(out+n,t->remaining);
        n += 8;
        clipWrite32(out+n,(uint32_t)item->name.length);
        n += 4;
        memcpy(out+n,item->name.bytes,item->name.length);
        n += item->name.length;
        t->offset++;
    }
    if (t->remaining) {
        ssize_t count = read(t->fd,out+n,MIN(t->remaining,ClipChunk+21-n));
        if (count <= 0) return 0;
        n += count;
        t->remaining -= count;
        t->offset += count;
    }
    if (!t->remaining && !treeCloseFile(t)) return 0;
    return n;
}

static BOOL treeStage(ClipboardTree *t, uint64_t total, NSURL *base, NSString *prefix) {
    if (!base) return NO;
    NSNumber *available = nil;
    if ([base getResourceValue:&available forKey:NSURLVolumeAvailableCapacityKey error:NULL] &&
        available && total > available.unsignedLongLongValue) return NO;
    NSURL *dir = [base URLByAppendingPathComponent:[prefix stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    if (![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO
        attributes:@{NSFilePosixPermissions:@0700} error:NULL]) return NO;
    t->directory = dir;
    t->received = [NSMutableArray array];
    t->total = total;
    return YES;
}

static BOOL treePrepare(ClipboardTree *t, uint64_t total) {
    return treeStage(t,total,treeCanonicalParent(NSFileManager.defaultManager.temporaryDirectory),@"BloodRTC-");
}

static BOOL treeReceive(ClipboardTree *t, const uint8_t *p, size_t n) {
    if (!t->remaining) {
        if (n < 14 || p[0] > 1 || t->offset >= t->total) return NO;
        BOOL dir = p[0];
        t->remaining = treeRead64(p+1);
        uint32_t length = clipRead32(p+9);
        if (length >= PATH_MAX || !length || length > n-13 || (dir && t->remaining) ||
            t->remaining > t->total-t->offset-1) return NO;
        NSString *path = [[NSString alloc] initWithBytes:p+13 length:length encoding:NSUTF8StringEncoding];
        if (!path.length) return NO;
        NSArray *parts = [path componentsSeparatedByString:@"/"];
        NSURL *url = t->directory;
        for (NSString *part in parts) {
            if (!treeName(part)) return NO;
            url = [url URLByAppendingPathComponent:part isDirectory:NO];
        }
        if (dir) {
            if (mkdir(url.fileSystemRepresentation,0700)) return NO;
        } else {
            t->fd = open(url.fileSystemRepresentation,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW_ANY|O_CLOEXEC,0600);
            if (t->fd < 0) return NO;
            NSString *tag = [NSString stringWithFormat:@"0083;%lx;BloodRTC;%@",
                (unsigned long)NSDate.date.timeIntervalSince1970,NSUUID.UUID.UUIDString];
            if (fsetxattr(t->fd,"com.apple.quarantine",tag.UTF8String,strlen(tag.UTF8String),0,0)) return NO;
        }
        if (parts.count == 1) [t->received addObject:url];
        p += 13+length;
        n -= 13+length;
        t->offset++;
    }
    if (n > t->remaining) return NO;
    while (n) {
        ssize_t count = write(t->fd,p,n);
        if (count <= 0) return NO;
        p += count;
        n -= count;
        t->offset += count;
        t->remaining -= count;
    }
    return t->remaining || treeCloseFile(t);
}

static BOOL treePublish(ClipboardTree *t, NSPasteboard *board, NSInteger change) {
    if (!t->received.count || t->remaining || t->offset != t->total || board.changeCount != change) return NO;
    [board clearContents];
    if (![board writeObjects:t->received]) return NO;
    if (clipDirectory) [NSFileManager.defaultManager removeItemAtURL:clipDirectory error:NULL];
    clipDirectory = t->directory;
    t->directory = nil;
    return YES;
}
