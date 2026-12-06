# Checkpoint — tapback heart implemented, geometry/AX verified

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 73-tapback-heart.patch.
- Heart tapback applies from the native context-menu picker; cell/Sticker frames and AX label match native geometry:
  - platter 37.7 x 43.7;
  - relative offset from bubble (-17.0, -27.8);
  - cell label "Your iMessage, hello from reference, You loved this, 3:14 PM" (U+202F before PM);
  - Sticker AX identifier.
- testTapbackHeartFixture passes; full suite 9/9 passed (71-full-suite-with-tapback.log).
- Demo isolation after tapback: 538 images, no ChatKit/BubbleKit, probe classes nil (73-unloaded-tapback.log).
- Visual limitations: heart is the standard red ❤️ emoji (native is lighter pink); tail is circle+lobe approximation; only .heart applies, other picker cells dismiss.
