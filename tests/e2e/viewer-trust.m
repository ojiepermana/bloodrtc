// Keep test records in a unique preferences suite, even if run alongside Host.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <assert.h>

static NSUserDefaults *store;
@interface TestPreferences : NSObject
@end
@implementation TestPreferences
+ (NSUserDefaults *)standardUserDefaults { return store; }
@end
#define NSUserDefaults TestPreferences
#import "../../apps/desktop/host/native/viewer_trust.h"
#undef NSUserDefaults
#import "../../apps/desktop/host/native/tailnet.m"

static BOOL consoleReady = YES;
BOOL hostConsoleReady(void) { return consoleReady; }

// Exercise direct-IP verification with an ephemeral key. No Keychain writes.
static NSString *const testOrigin = @"http://192.168.1.5:7445";
static NSString *const testOffer = @"v=0\r\n";

static NSData *newViewer(NSDictionary **signedHeaders) {
    NSDictionary *attributes = @{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
                                 (__bridge id)kSecAttrKeySizeInBits:@256,
                                 (__bridge id)kSecAttrIsPermanent:@NO};
    SecKeyRef secret = SecKeyCreateRandomKey((__bridge CFDictionaryRef)attributes, NULL);
    assert(secret);
    SecKeyRef public = SecKeyCopyPublicKey(secret);
    NSData *raw = CFBridgingRelease(SecKeyCopyExternalRepresentation(public, NULL));
    CFRelease(public);
    NSString *origin = testOrigin, *challenge = NSUUID.UUID.UUIDString;
    NSData *offer = [testOffer dataUsingEncoding:NSUTF8StringEncoding];
    NSString *message = [NSString stringWithFormat:@"Streamly viewer v1\n%@\n%@\n%@", origin, challenge, testOffer];
    NSData *proof = CFBridgingRelease(SecKeyCreateSignature(secret, kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
        (__bridge CFDataRef)[message dataUsingEncoding:NSUTF8StringEncoding], NULL));
    CFRelease(secret);
    NSDictionary *headers = @{@"x-viewer-key":[raw base64EncodedStringWithOptions:0],
                              @"x-viewer-signature":[proof base64EncodedStringWithOptions:0],
                              @"x-viewer-challenge":challenge};
    assert(!verifyViewer(headers, origin, nil, offer));
    assert(!verifyViewer(headers, origin, NSUUID.UUID.UUIDString, offer));
    assert(!verifyViewer(headers, origin, challenge, [NSData data]));
    NSData *verified = verifyViewer(headers, origin, challenge, offer);
    assert(verified.length == 65 && [verified isEqual:raw]);
    if (signedHeaders) *signedHeaders = headers;
    return verified;
}

static NSString *rows(void) {
    uint8_t bytes[512];
    size_t n = desktop_trust_rows(bytes, sizeof bytes);
    return [[NSString alloc] initWithBytes:bytes length:n encoding:NSASCIIStringEncoding];
}

static void records(NSData *viewer) {
    assert(!desktop_trust_count() && !desktop_trust_grant() && !viewerCode().length);
    assert(!desktop_trust_record(1, 1, 1, 1));
    verifiedViewer = viewer;
    NSString *key = [viewer base64EncodedStringWithOptions:0];
    NSString *code = viewerCode();
    assert(code.length == 16);
    for (uint8_t mask = 0; mask < 16; mask++) {
        // Numeric V1 entries only permit Virtual Retina. New entries use
        // exactly one of Virtual Retina (1) or the physical display (8).
        [store setObject:@{key:@(mask)} forKey:trustStore];
        assert(desktop_trust_grant() == ((mask & 9) == 1 ? mask : 0));
        NSDictionary *record = @{@"access":@(mask), @"autoConnect":@YES};
        [store setObject:@{key:record} forKey:trustStore];
        if ((mask & 9) != 1 && (mask & 9) != 8) {
            assert(!desktop_trust_grant() && !rows().length);
            continue;
        }
        assert(desktop_trust_grant() == mask);
        for (uint8_t remember = 0; remember <= 1; remember++) {
            assert(desktop_trust_record(mask & 1, (mask >> 1) & 1, (mask >> 2) & 1, remember));
            assert(desktop_trust_count() == 1 && desktop_trust_grant() == (remember ? mask : 0));
            NSString *expected = [NSString stringWithFormat:@"%@|%@|%u|%u\n", key, code, mask, remember];
            assert([rows() isEqual:expected]);
            uint8_t small[16];
            assert(!desktop_trust_rows(small, sizeof small));
        }
    }
    assert(!desktop_trust_record(2, 1, 1, 1) && !desktop_trust_record(1, 2, 1, 1));
    assert(!desktop_trust_record(1, 1, 2, 1) && !desktop_trust_record(1, 1, 1, 2));
    for (id value in @[@"1", @[], @{}, @(-1), @1.0, @1.5, @YES, @17, @257,
                       @{@"access":@"1", @"autoConnect":@YES}, @{@"access":@YES, @"autoConnect":@YES},
                       @{@"access":@3.0, @"autoConnect":@YES}, @{@"access":@8, @"autoConnect":@1},
                       @{@"access":@3}, @{@"access":@8, @"autoConnect":@"yes"}]) {
        [store setObject:@{key:value} forKey:trustStore];
        assert(!desktop_trust_grant());
    }
    [store setObject:@{code:@7, @"bad key":@7} forKey:trustStore];
    assert(!desktop_trust_grant() && !rows().length);
    desktop_trust_forget();
}

static void revocation(NSData *first, NSData *second) {
    verifiedViewer = first;
    assert(desktop_trust_record(0, 1, 0, 1));
    NSString *code = viewerCode();
    verifiedViewer = second;
    assert(!desktop_trust_grant() && desktop_trust_record(1, 0, 1, 1));
    assert(desktop_trust_count() == 2 && desktop_trust_grant() == 5);
    NSData *key = [first base64EncodedDataWithOptions:0];
    desktop_trust_remove((const uint8_t *)code.UTF8String, code.length);
    desktop_trust_remove(key.bytes, key.length - 1);
    assert(desktop_trust_count() == 2);
    desktop_trust_remove(key.bytes, key.length);
    desktop_trust_remove(key.bytes, key.length);
    assert(desktop_trust_count() == 1 && desktop_trust_grant() == 5);
    verifiedViewer = first;
    assert(!desktop_trust_grant());
    assert(desktop_trust_record(0, 0, 0, 0) && !desktop_trust_grant());
    desktop_trust_forget();
    verifiedViewer = second;
    assert(!desktop_trust_count() && !desktop_trust_grant() && !rows().length);
}

static void pauses(NSData *first, NSData *second) {
    assert(!desktop_trust_count());
    verifiedViewer = nil;
    desktop_trust_active();
    desktop_trust_pause();
    assert(!desktop_trust_count());
    // Legacy grants retain their exact access mask when paused.
    [store setObject:@{[first base64EncodedStringWithOptions:0]:@5} forKey:trustStore];
    verifiedViewer = first;
    desktop_trust_pause();
    desktop_trust_pause();
    assert(desktop_trust_grant() == 5 && !viewerGrant(first, YES));
    verifiedViewer = second;
    assert(desktop_trust_record(0, 1, 0, 1));
    desktop_trust_active();
    assert(viewerGrant(second, YES) == 10 && !viewerGrant(first, YES));
    verifiedViewer = first;
    desktop_trust_active();
    assert(viewerGrant(first, YES) == 5 && viewerGrant(second, YES) == 10);
    assert(desktop_trust_record(0, 0, 0, 0));
    desktop_trust_pause();
    desktop_trust_active();
    assert(!viewerGrant(first, YES) && !desktop_trust_grant());
    desktop_trust_forget();
    desktop_trust_active();
    assert(!desktop_trust_count());
}

// Feed the Host parser directly. No network interface or real session is used.
static TailRequest *request(ShareRoute *route, NSString *verb, NSDictionary *proof, NSInteger status) {
    TailRequest *c = [TailRequest new];
    c.fd = -1;
    c.route = route;
    c.peer = @"192.168.1.9";
    NSMutableString *wire = [NSMutableString stringWithFormat:
        @"%@ HTTP/1.1\r\nHost: 192.168.1.5:7445\r\nX-Streamly-Viewer: 1\r\n", verb];
    for (NSString *name in proof) [wire appendFormat:@"%@: %@\r\n", name, proof[name]];
    if ([verb hasPrefix:@"POST"]) {
        [wire appendFormat:@"Origin: %@\r\nContent-Type: application/sdp\r\nContent-Length: %lu\r\n\r\n%@",
            testOrigin, (unsigned long)testOffer.length, testOffer];
    } else [wire appendString:@"\r\n"];
    c.input = [[wire dataUsingEncoding:NSASCIIStringEncoding] mutableCopy];
    assert(parse(c));
    if (status) {
        NSString *response = [[NSString alloc] initWithData:c.reply encoding:NSASCIIStringEncoding];
        assert(([response hasPrefix:[NSString stringWithFormat:@"HTTP/1.1 %ld ", (long)status]]));
        assert(!c.waiting);
    } else assert(c.waiting && !c.reply);
    return c;
}

static void resumeRequests(NSData *viewer, NSDictionary *proof) {
    NSURL *dir = [[NSURL fileURLWithPath:NSTemporaryDirectory()] URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
    assert([NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:nil]);
    assert(tail_begin(dir) == 0);
    NSURL *offer = [dir URLByAppendingPathComponent:@"offer"];
    ShareRoute *route = [ShareRoute new];
    route.origin = testOrigin;
    route.challenge = proof[@"x-viewer-challenge"];
    route.challengeExpiry = now() + 60;
    NSString *resume = @"POST /viewer/resume";
    request(route, resume, proof, 403);
    verifiedViewer = viewer;
    assert(desktop_trust_record(1, 0, 0, 0));
    verifiedViewer = nil;
    request(route, resume, proof, 403);
    verifiedViewer = viewer;
    assert(desktop_trust_record(1, 0, 0, 1));
    verifiedViewer = nil;
    request(route, resume, nil, 403);
    route.challengeExpiry = 0;
    request(route, resume, proof, 403);
    assert(!selected && !verifiedViewer && !requester && ![NSData dataWithContentsOfURL:offer]);
    route.challengeExpiry = now() + 60;
    consoleReady = NO;
    request(route, @"GET /viewer/challenge", @{@"X-Streamly-Resume":@"1"}, 409);
    request(route, @"GET /viewer/challenge", nil, 200);
    request(route, resume, proof, 409);
    request(route, resume, nil, 403);
    assert(!selected && !verifiedViewer && !requester && ![NSData dataWithContentsOfURL:offer]);
    consoleReady = YES;
    request(route, @"GET /viewer/challenge", @{@"X-Streamly-Resume":@"1"}, 200);
    request(route, resume, proof, 0);
    assert([verifiedViewer isEqual:viewer] && desktop_trust_grant() == 1);
    request(route, @"GET /viewer/challenge", nil, 409);
    request(route, resume, nil, 409);
    request(route, @"POST /viewer", nil, 403);
    assert(selected == route && desktop_trust_grant() == 1 && [route.challenge isEqual:proof[@"x-viewer-challenge"]]);
    assert([[NSData dataWithContentsOfURL:offer] isEqual:[testOffer dataUsingEncoding:NSASCIIStringEncoding]]);
    desktop_trust_pause();
    assert(tail_begin(dir) == 0 && [NSFileManager.defaultManager removeItemAtURL:offer error:nil]);
    request(route, resume, proof, 403);
    assert(!selected && !verifiedViewer && ![NSData dataWithContentsOfURL:offer]);
    request(route, @"POST /viewer", proof, 0);
    assert(desktop_trust_grant() == 1 && !viewerGrant(viewer, YES));
    desktop_trust_active();
    assert(viewerGrant(viewer, YES) == 1);
    assert(tail_begin(dir) == 0 && [NSFileManager.defaultManager removeItemAtURL:offer error:nil]);
    desktop_trust_forget();
    request(route, resume, proof, 403);
    assert(!selected && !verifiedViewer && ![NSData dataWithContentsOfURL:offer]);
    request(route, @"POST /viewer", proof, 0);
    assert([verifiedViewer isEqual:viewer] && !desktop_trust_grant());
    tail_stop();
    assert([NSFileManager.defaultManager removeItemAtURL:dir error:nil]);
}

int main(void) {
    @autoreleasepool {
        NSString *suite = [@"local.streamly.test." stringByAppendingString:NSUUID.UUID.UUIDString];
        store = [[NSUserDefaults alloc] initWithSuiteName:suite];
        NSDictionary *proof = nil;
        NSData *first = newViewer(&proof);
        NSData *second = newViewer(NULL);
        records(first);
        revocation(first, second);
        pauses(first, second);
        resumeRequests(first, proof);
        [store removePersistentDomainForName:suite];
        puts("PASS signed Viewer identity, grants, legacy masks, pause, console readiness and revocation");
    }
}
