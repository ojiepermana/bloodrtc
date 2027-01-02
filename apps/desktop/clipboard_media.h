#pragma once
#import <AppKit/AppKit.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/xattr.h>
#include <unistd.h>

enum { ClipLimit = 16 * 1024 * 1024, ClipChunk = 60 * 1024, ClipPNG = 1, ClipFiles = 2 };

static uint32_t clipRead32(const uint8_t *p) {
    uint32_t value;
    memcpy(&value,p,4);
    return ntohl(value);
}
static void clipWrite32(uint8_t *p, uint32_t value) {
    value = htonl(value);
    memcpy(p,&value,4);
}

static BOOL clipSafeName(NSString *name) {
    if (!name.length || [name hasPrefix:@"."] || ![name isEqual:name.lastPathComponent]) return NO;
    if ([name rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/:\\"]].location != NSNotFound ||
        [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return NO;
    return [name lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 255;
}

// Repeated [name length, file length, UTF-8 basename, contents]. Never transmit paths.
static NSData *clipFileData(NSPasteboard *board) {
    NSArray<NSURL *> *urls = [board readObjectsForClasses:@[NSURL.class]
        options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
    if (!urls.count || urls.count > 32 || urls.count != board.pasteboardItems.count) return nil;
    NSMutableData *batch = [NSMutableData data];
    for (NSURL *url in urls) {
        if (!url.isFileURL || !clipSafeName(url.lastPathComponent)) return nil;
        NSData *name = [url.lastPathComponent dataUsingEncoding:NSUTF8StringEncoding];
        int fd = open(url.fileSystemRepresentation,O_RDONLY|O_NONBLOCK|O_NOFOLLOW|O_CLOEXEC);
        if (fd < 0) return nil;
        struct stat st;
        if (fstat(fd,&st) || !S_ISREG(st.st_mode) || st.st_size < 0 ||
            st.st_size > ClipLimit || batch.length + 8 + name.length + st.st_size > ClipLimit) {
            close(fd);
            return nil;
        }
        uint32_t lengths[] = {htonl((uint32_t)name.length),htonl((uint32_t)st.st_size)};
        [batch appendBytes:lengths length:sizeof lengths];
        [batch appendData:name];
        NSUInteger start = batch.length;
        [batch increaseLengthBy:(NSUInteger)st.st_size];
        size_t copied = 0;
        while (copied < st.st_size) {
            ssize_t n = read(fd,(uint8_t *)batch.mutableBytes+start+copied,st.st_size-copied);
            if (n <= 0) break;
            copied += n;
        }
        close(fd);
        if (copied != st.st_size) return nil;
    }
    return batch;
}

// Stage a complete batch in a fresh private directory. No overwrites or executable bits.
static NSArray<NSURL *> *clipStageFiles(NSData *batch, NSURL *directory) {
    NSMutableArray *urls = [NSMutableArray array];
    const uint8_t *p = batch.bytes;
    NSUInteger left = batch.length;
    while (left) {
        if (left < 8 || urls.count >= 32) return nil;
        uint32_t n = clipRead32(p), size = clipRead32(p+4);
        if (!n || n > 255 || n > left-8 || size > left-8-n) return nil;
        NSString *name = [[NSString alloc] initWithBytes:p+8 length:n encoding:NSUTF8StringEncoding];
        if (!clipSafeName(name)) return nil;
        NSURL *url = [directory URLByAppendingPathComponent:name isDirectory:NO];
        int fd = open(url.fileSystemRepresentation,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);
        if (fd < 0) return nil;
        NSString *tag = [NSString stringWithFormat:@"0083;%lx;Streamly;%@",
            (unsigned long)NSDate.date.timeIntervalSince1970,NSUUID.UUID.UUIDString];
        BOOL ok = fsetxattr(fd,"com.apple.quarantine",tag.UTF8String,strlen(tag.UTF8String),0,0) == 0 &&
            write(fd,p+8+n,size) == size;
        if (close(fd) || !ok) return nil;
        [urls addObject:url];
        left -= 8+n+size;
        p += 8+n+size;
    }
    return urls;
}

static BOOL clipValidPNG(NSData *data) {
    if (data.length < 33 || data.length > ClipLimit ||
        memcmp(data.bytes,"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR",16)) return NO;
    const uint8_t *p = data.bytes;
    uint64_t width = clipRead32(p+16), height = clipRead32(p+20);
    return width && height && width * height <= 24000000 &&
        [NSBitmapImageRep imageRepWithData:data] != nil;
}

static NSData *clipImageData(NSPasteboard *board) {
    NSData *png = [board dataForType:NSPasteboardTypePNG];
    if (!png) {
        NSData *tiff = [board dataForType:NSPasteboardTypeTIFF];
        if (!tiff.length || tiff.length > 100000000) return nil;
        NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithData:tiff];
        if (!bitmap || bitmap.pixelsWide > 24000000 / MAX(1,bitmap.pixelsHigh)) return nil;
        png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    }
    return clipValidPNG(png) ? png : nil;
}

static NSURL *clipDirectory;

static BOOL clipPublish(NSPasteboard *board, uint8_t kind, NSData *data, NSInteger expected) {
    if (kind == ClipPNG) {
        if (!clipValidPNG(data) || board.changeCount != expected) return NO;
        [board clearContents];
        return [board setData:data forType:NSPasteboardTypePNG];
    }
    if (kind != ClipFiles) return NO;
    NSURL *dir = [NSFileManager.defaultManager.temporaryDirectory
        URLByAppendingPathComponent:[@"Streamly-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:NULL]) return NO;
    NSArray *urls = clipStageFiles(data,dir);
    if (urls.count && board.changeCount == expected) {
        [board clearContents];
        if ([board writeObjects:urls]) {
            if (clipDirectory) [fm removeItemAtURL:clipDirectory error:NULL];
            clipDirectory = dir;
            return YES;
        }
    }
    [fm removeItemAtURL:dir error:NULL];
    return NO;
}
