# Review, main, 2026-12-28

**Reviewed by**: gpt-6 (author on gpt-6.3-astra and gpt-6.2-sol)
**Scope**: 27 files, uncommitted against 4102e0249082929487d2d0f730ea828de85778cd
**Verdict**: Changes requested

## Summary
The change adds an opt-in level 4.2 receiver and a macOS benchmark for the native desktop path, with separate GPU and window observations and per-session reporting. The recorded local runs cover the intended end-to-end path; the new message validators still need negative tests before the complete scope can be approved. Final tests and incremental Graphify remain leader-owned gates.

## Major
### 🟠 Benchmark message validation lacks negative tests, `apps/desktop/viewer/bench.blood:26`
**Problem**: The new ACK validator and the corresponding Host request validator at `apps/desktop/host/bench.blood:23` have multiple rejection branches, but no tests exercise malformed lengths, message type, ID, choice, ordering, or duplicate acknowledgements. The benchmark analysis tests construct already-decoded traces and the recorded real sessions exercise valid messages only.
**Why it matters**: These checks establish that reported RTT and visual response belong to the expected input. A regression in a rejection branch could accept unrelated responses or terminate otherwise valid measurement without being caught by the configured test suite.
**Suggested fix**: Add focused tests for valid messages and the rejection cases on both validators, including duplicates and out-of-order IDs, then rerun the appropriate Blood checks and tests.

## Strengths
- Profile 4.2 is explicitly opt-in, with a test that rejects a mismatched answer and permits a valid retry.
- Analysis retains missing stable markers, checks independent RTP and pixel evidence, and tests incomplete, reordered, and missing-visual traces.

## Test coverage
The analyzer has three fixture tests and the receiver has a profile-negotiation test. The development report records four native sessions and wider macOS regressions, including a previously intermittent test; these are development evidence, not the final gate. Negative tests for the new benchmark message validators are missing. The final macOS run and Graphify incremental update were not part of this independent review.

# Review cycle 2, main, 2026-12-28

**Reviewed by**: gpt-6 (author on gpt-6.3-astra and gpt-6.2-sol)
**Scope**: 30 files, uncommitted against 4102e0249082929487d2d0f730ea828de85778cd, including untracked files
**Verdict**: Approve

## Summary
The complete 0038 diff adds an opt-in receiver profile and a macOS loopback benchmark with independent capture, GPU, and window evidence. The previous major finding BUG-002 is resolved by direct tests of both message validators; no remaining blocker or major was identified. Final macOS tests and incremental Graphify remain separate leader-owned gates.

## Strengths
- The receiver keeps the original profile as the default and checks the answer against the profile actually offered, including rejection and retry coverage.
- The benchmark records missing and reordered markers rather than interpolating them and distinguishes GPU completion from window observation.

## Test coverage
New Host tests cover valid alternating choices, ID boundaries, incorrect lengths, versions, types, IDs and choices. Viewer tests cover valid acknowledgements, no outstanding request, duplicates, malformed and unrelated replies, and preservation of existing receipt times. These resolve BUG-002. Analyzer fixtures cover full, missing, reordered, mismatched and incomplete evidence; development evidence records four macOS sessions and a 212/212 uncached Blood test run. I did not independently rerun those tests in this review.

# Review cycle 3, main, 2026-12-28

**Reviewed by**: gpt-6 (author on gpt-6.3-astra and gpt-6.2-sol)
**Scope**: 31 files, uncommitted against 4102e0249082929487d2d0f730ea828de85778cd, including untracked files
**Verdict**: Approve

## Summary
The complete 0038 change adds an opt-in 4.2 receiver and a macOS loopback measurement path. The latest scheduling repair targets each window's display link and pairs latency-sensitive activity with cleanup; the analyzer still requires real markers and keeps its original cadence threshold. No blocker or major was identified in this review. Fresh final tests and incremental Graphify remain separate gates; the earlier failures in the test report precede this repair and do not establish a final pass.

## Strengths
- The default receiver profile remains unchanged and the selected profile is checked against the answer, with rejection and retry coverage.
- The benchmark checks captured and returned pixel markers independently, preserves gaps and reports GPU completion separately from window observation.

## Test coverage
Receiver negotiation, message validation and analysis fixtures exercise valid and invalid paths. The recorded post-repair development run covers the scheduling changes through four native sessions; a fresh final run and the full regression gate are still required. I did not independently rerun tests during this review.
