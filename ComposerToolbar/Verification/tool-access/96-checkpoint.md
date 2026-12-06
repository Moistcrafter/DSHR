# Checkpoint — matched two-to-three sequences

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 96-matched-sequences.patch (includes TapbackHeart imageset binaries).
- Corrected: 114.3 pt is a cross-fixture diagnostic; native one-message post-send/text-cell vs demo two-message post-send/bubble-cell.
- Matched native and demo two-to-three sequences captured with same draft and keyboard state.
- Proxy bubble gaps (NOT like-for-like geometry; native Sticker vs full-width demo cell): native 136.3 -> 85.9 pt; demo 331.7 -> 283.7 pt. Differences are cross-fixture due missing native date/Delivered rows and bottom anchoring.
- No frame-aligned native flight/brightness trace: native recording ended before send. Not established.
- Tapback renderer remains fixture-only; production does not render badges.
- testControlledSendParity passes; full suite 10/10 (96-full-suite-pair.log).
- Simulator serialized; changes uncommitted.
