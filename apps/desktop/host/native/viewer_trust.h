// One verified, direct Viewer per signaling session. Only public keys and
// the local permission decision are persisted. The UI thread owns both.
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

static NSString *const trustStore = @"StreamlyTrustedViewersV1";
static NSData *verifiedViewer;

static NSData *verifyViewer(NSDictionary *headers, NSString *origin, NSString *challenge, NSData *offer) {
    if (!challenge || ![headers[@"x-viewer-challenge"] isEqual:challenge]) return nil;
    NSString *key = headers[@"x-viewer-key"], *proof = headers[@"x-viewer-signature"];
    if (!key || !proof) return nil;
    NSData *raw = [[NSData alloc] initWithBase64EncodedString:key options:0];
    NSData *signature = [[NSData alloc] initWithBase64EncodedString:proof options:0];
    if (raw.length != 65 || ((const uint8_t *)raw.bytes)[0] != 4 || !signature.length) return nil;
    NSDictionary *attributes = @{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
                                 (__bridge id)kSecAttrKeyClass:(__bridge id)kSecAttrKeyClassPublic};
    SecKeyRef publicKey = SecKeyCreateWithData((__bridge CFDataRef)raw,(__bridge CFDictionaryRef)attributes,NULL);
    if (!publicKey) return nil;
    NSString *prefix = [NSString stringWithFormat:@"Streamly viewer v1\n%@\n%@\n",origin,challenge];
    NSMutableData *message = [[prefix dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:offer];
    BOOL valid = SecKeyVerifySignature(publicKey,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
        (__bridge CFDataRef)message,(__bridge CFDataRef)signature,NULL);
    CFRelease(publicKey);
    return valid ? raw : nil;
}

static NSString *fingerprint(NSData *key) {
    if (!key) return @"";
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(key.bytes,(CC_LONG)key.length,digest);
    NSMutableString *code = [NSMutableString string];
    for (int i=0;i<8;i++) [code appendFormat:@"%02X",digest[i]];
    return code;
}

NSString *viewerCode(void) { return fingerprint(verifiedViewer); }

static NSDictionary *viewerRecords(void) {
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:trustStore] ?: @{};
}

uint64_t desktop_trust_count(void) {
    @autoreleasepool { return viewerRecords().count; }
}

// Exactly one display: 1 = Virtual Retina, 8 = main. 2 = input, 4 = audio.
// Legacy numeric entries only ever authorized Virtual Retina. New entries
// explicitly distinguish the last manual approval from a reusable grant.
static uint8_t viewerAccess(id record, BOOL *automatic) {
    *automatic = NO;
    BOOL legacy = [record isKindOfClass:NSNumber.class];
    if (!legacy && ![record isKindOfClass:NSDictionary.class]) return 0;
    NSNumber *access = legacy ? record : record[@"access"];
    if (![access isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)access) != CFNumberGetTypeID() ||
        CFNumberIsFloatType((__bridge CFNumberRef)access)) return 0;
    NSInteger bits = access.integerValue;
    if (![access isEqual:@(bits)] || bits < 1 || bits > 14) return 0;
    if ((bits & 9) != 1 && (legacy || (bits & 9) != 8)) return 0;
    *automatic = legacy || record[@"autoConnect"] == (__bridge id)kCFBooleanTrue;
    return (uint8_t)bits;
}

static uint8_t viewerGrant(NSData *viewer, BOOL resuming) {
    if (!viewer) return 0;
    id record = viewerRecords()[[viewer base64EncodedStringWithOptions:0]];
    if (resuming && [record isKindOfClass:NSDictionary.class] && record[@"resumePaused"]) return 0;
    BOOL automatic;
    uint8_t bits = viewerAccess(record, &automatic);
    return automatic ? bits : 0;
}

uint8_t desktop_trust_grant(void) {
    @autoreleasepool { return viewerGrant(verifiedViewer, NO); }
}

// An explicit stop blocks background recovery across Host restarts. Retain
// the grant for a user-initiated connection and clear the pause only after
// its verified data channel opens.
static void setResumePaused(BOOL paused) {
    if (!verifiedViewer) return;
    NSString *key = [verifiedViewer base64EncodedStringWithOptions:0];
    NSMutableDictionary *records = [viewerRecords() mutableCopy];
    id record = records[key];
    BOOL automatic;
    uint8_t bits = viewerAccess(record, &automatic);
    if (!bits || !automatic) return;
    BOOL wasPaused = [record isKindOfClass:NSDictionary.class] && record[@"resumePaused"];
    if (wasPaused == paused) return;
    NSMutableDictionary *updated = [record isKindOfClass:NSDictionary.class] ? [record mutableCopy]
        : [@{@"access":@(bits), @"autoConnect":@YES} mutableCopy];
    if (paused) updated[@"resumePaused"] = @YES;
    else [updated removeObjectForKey:@"resumePaused"];
    records[key] = updated;
    [NSUserDefaults.standardUserDefaults setObject:records forKey:trustStore];
}

void desktop_trust_pause(void) {
    @autoreleasepool { setResumePaused(YES); }
}

void desktop_trust_active(void) {
    @autoreleasepool { setResumePaused(NO); }
}

uint8_t desktop_trust_record(uint8_t retina, uint8_t control, uint8_t audio, uint8_t remember) {
    @autoreleasepool {
        if (!verifiedViewer || retina > 1 || control > 1 || audio > 1 || remember > 1) return 0;
        NSString *key = [verifiedViewer base64EncodedStringWithOptions:0];
        NSMutableDictionary *records = [viewerRecords() mutableCopy];
        records[key] = @{@"access":@((retina ? 1 : 8) | control << 1 | audio << 2), @"autoConnect":(remember ? @YES : @NO)};
        [NSUserDefaults.standardUserDefaults setObject:records forKey:trustStore];
        return [viewerRecords()[key] isEqual:records[key]];
    }
}

// The displayed short code never authorizes or revokes a Viewer. Carry the
// complete public key through the UI so a stale row cannot delete another key.
size_t desktop_trust_rows(uint8_t *dst, size_t capacity) {
    @autoreleasepool {
        NSDictionary *records = viewerRecords();
        NSMutableString *rows = [NSMutableString string];
        for (NSString *key in [records.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
            NSData *raw = [[NSData alloc] initWithBase64EncodedString:key options:0];
            BOOL automatic;
            uint8_t access = viewerAccess(records[key], &automatic);
            if (!access || raw.length != 65 || ![key isEqual:[raw base64EncodedStringWithOptions:0]]) continue;
            [rows appendFormat:@"%@|%@|%u|%d\n", key, fingerprint(raw), access, automatic];
        }
        NSData *bytes = [rows dataUsingEncoding:NSASCIIStringEncoding];
        if (bytes.length > capacity) return 0;
        [bytes getBytes:dst length:bytes.length];
        return bytes.length;
    }
}

void desktop_trust_remove(const uint8_t *key, size_t length) {
    @autoreleasepool {
        NSString *name = [[NSString alloc] initWithBytes:key length:length encoding:NSASCIIStringEncoding];
        NSMutableDictionary *records = [viewerRecords() mutableCopy];
        if (name && records[name]) {
            [records removeObjectForKey:name];
            [NSUserDefaults.standardUserDefaults setObject:records forKey:trustStore];
        }
    }
}

void desktop_trust_forget(void) {
    @autoreleasepool { [NSUserDefaults.standardUserDefaults removeObjectForKey:trustStore]; }
}
