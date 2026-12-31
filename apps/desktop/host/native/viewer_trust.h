// One verified, direct Viewer per signaling session. Only public keys and
// the local permission decision are persisted. The UI thread owns both.
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

static NSString *const trustStore = @"BloodRTCTrustedViewersV1";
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
    NSString *prefix = [NSString stringWithFormat:@"BloodRTC viewer v1\n%@\n%@\n",origin,challenge];
    NSMutableData *message = [[prefix dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:offer];
    BOOL valid = SecKeyVerifySignature(publicKey,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
        (__bridge CFDataRef)message,(__bridge CFDataRef)signature,NULL);
    CFRelease(publicKey);
    return valid ? raw : nil;
}

NSString *viewerCode(void) {
    if (!verifiedViewer) return @"";
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(verifiedViewer.bytes,(CC_LONG)verifiedViewer.length,digest);
    NSMutableString *code = [NSMutableString string];
    for (int i=0;i<8;i++) [code appendFormat:@"%02X",digest[i]];
    return code;
}

static NSDictionary *trustedViewers(void) {
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:trustStore] ?: @{};
}

uint8_t desktop_trust_count(void) {
    @autoreleasepool { return MIN(255,trustedViewers().count); }
}

// Bits: 1 = virtual display, 2 = input, 4 = system audio.
uint8_t desktop_trust_grant(void) {
    @autoreleasepool {
        if (!verifiedViewer) return 0;
        id grant = trustedViewers()[[verifiedViewer base64EncodedStringWithOptions:0]];
        if (![grant isKindOfClass:NSNumber.class]) return 0;
        NSInteger bits = [grant integerValue];
        return bits >= 1 && bits <= 7 && (bits & 1) ? bits : 0;
    }
}

uint8_t desktop_trust_remember(uint8_t control, uint8_t audio) {
    @autoreleasepool {
        if (!verifiedViewer || control > 1 || audio > 1) return 0;
        NSMutableDictionary *viewers = [trustedViewers() mutableCopy];
        viewers[[verifiedViewer base64EncodedStringWithOptions:0]] = @(1 | control << 1 | audio << 2);
        [NSUserDefaults.standardUserDefaults setObject:viewers forKey:trustStore];
        return desktop_trust_grant() != 0;
    }
}

void desktop_trust_forget(void) {
    @autoreleasepool { [NSUserDefaults.standardUserDefaults removeObjectForKey:trustStore]; }
}
