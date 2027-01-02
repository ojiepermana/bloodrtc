// Persistent signing identity for direct sessions. Only the public fingerprint
// is advertised. Keep development and installed bundles on the same identity.
static SecKeyRef hostKey;
static NSData *hostPublic;
static NSNetService *announcement;

static void loadHostIdentity(void) {
    if (hostKey) return;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *base = [fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *folder = [base URLByAppendingPathComponent:@"BloodRTC Host" isDirectory:YES];
    if (!folder || ![fm createDirectoryAtURL:folder withIntermediateDirectories:YES
        attributes:@{NSFilePosixPermissions:@0700} error:nil]) return;
    NSURL *file = [folder URLByAppendingPathComponent:@"identity.p256"];
    NSDictionary *attributes = @{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
                                 (__bridge id)kSecAttrKeySizeInBits:@256};
    NSData *bytes = [NSData dataWithContentsOfURL:file];
    if (!bytes) {
        SecKeyRef key = SecKeyCreateRandomKey((__bridge CFDictionaryRef)attributes,NULL);
        if (!key) return;
        bytes = CFBridgingRelease(SecKeyCopyExternalRepresentation(key,NULL));
        CFRelease(key);
        if (!bytes || ![bytes writeToURL:file options:NSDataWritingWithoutOverwriting error:nil]) return;
    }
    if (![fm setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:file.path error:nil]) return;
    NSMutableDictionary *options = [attributes mutableCopy];
    options[(__bridge id)kSecAttrKeyClass] = (__bridge id)kSecAttrKeyClassPrivate;
    SecKeyRef key = SecKeyCreateWithData((__bridge CFDataRef)bytes,(__bridge CFDictionaryRef)options,NULL);
    if (!key) return;
    SecKeyRef pub = SecKeyCopyPublicKey(key);
    if (pub) {
        hostPublic = CFBridgingRelease(SecKeyCopyExternalRepresentation(pub,NULL));
        CFRelease(pub);
    }
    if (hostPublic.length == 65) hostKey = key;
    else CFRelease(key);
}

static void advertiseHost(BOOL enabled, int port) {
    if (!enabled) {
        [announcement stop];
        announcement = nil;
    } else if (!announcement) {
        loadHostIdentity();
        if (!hostKey) return;
        announcement = [[NSNetService alloc] initWithDomain:@"local." type:@"_bloodrtc._tcp."
            name:fingerprint(hostPublic) port:port];
        [announcement publish];
    }
}

static NSString *hostProof(NSString *origin, NSString *nonce, NSData *body) {
    if (!hostKey || !nonce || !body) return @"";
    NSString *prefix = [NSString stringWithFormat:@"BloodRTC host v1\n%@\n%@\n",origin,nonce];
    NSMutableData *message = [[prefix dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:body];
    NSData *sig = CFBridgingRelease(SecKeyCreateSignature(hostKey,
        kSecKeyAlgorithmECDSASignatureMessageX962SHA256,(__bridge CFDataRef)message,NULL));
    if (!sig) return @"";
    return [NSString stringWithFormat:@"X-Host-Key: %@\r\nX-Host-Proof: %@\r\n",
        [hostPublic base64EncodedStringWithOptions:0],[sig base64EncodedStringWithOptions:0]];
}
