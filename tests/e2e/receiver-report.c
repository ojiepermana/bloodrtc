// Viewer fixture only. Keep the negotiated reporter, source, timing, SDES
// and feedback. Send two RR packets in one compound before the Host samples.
// Wait for the previous encoder call before advancing to the next interval.
// Repeating a sequence number while waiting also exercises stale suppression.
static int32_t scripted_reports(uint8_t *packet, size_t cap, int32_t n) {
    if (!getenv("STREAMLY_TEST_RR") || n < 32 || word(packet) != 0x81c90007) return n;
    static const uint8_t losses[] = {6, 0, 0, 0, 6};
    int first = 0;
    if (access("FIXTURE_DIR/rr-16000000", F_OK) == 0) first = 2;
    if (access("FIXTURE_DIR/rr-16800000", F_OK) == 0) first = 4;
    if (first < 4) {
        if ((size_t)n + 32 > cap) return -1;
        memmove(packet + 32, packet, n);
        n += 32;
    }
    for (int i = first; i < first + (first < 4 ? 2 : 1); i++) {
        uint8_t *rr = packet + (i - first) * 32;
        rr[12] = losses[i];
        uint32_t highest = htonl(1000 + 100 * i);
        memcpy(rr + 16, &highest, sizeof(highest));
    }
    return n;
}
