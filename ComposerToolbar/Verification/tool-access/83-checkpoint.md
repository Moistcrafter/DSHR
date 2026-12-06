# Checkpoint — final tapback heart rendering

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 83-tapback-final.patch (includes TapbackHeart.imageset binaries).
- Badge uses native heart_108 pink asset at 44/88/132 px; picker heart_072 is visually identical in the catalog.
- Tail is a circle plus overlapping lobe approximation; attached but not the native tapered vector path.
- Geometry/AX unchanged: platter 37.7x43.7, offset (-17,-27.8), label "...You loved this, 3:14 PM".
- testTapbackHeartFixture passes; full suite 9/9 (83-full-suite-final-tapback.log).
- Isolation was re-verified before the final visual-only tail change: 538 images, no ChatKit/BubbleKit.

## Heart asset identity added

Native picker uses heart_072 at 44x44; heart_072/heart_073/heart_108 have the same pink rendering. Bundled TapbackHeart uses heart_108; identity documented in 84-heart-asset-identity.md. Tail remains an overlapping-lobe approximation, not the native tapered vector.
