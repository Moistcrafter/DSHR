# Native platter layer frames — corrected scope

## What the 87 log actually proves

87-native-tapback-layers.log records CALayer and UIView frames and null contents. It does NOT record:
- mask paths or corner radii,
- compositing/blend modes,
- the five platter sublayers' geometry beyond their frames,
- any serialized platter mask or image asset.

## Native structure

The live applied tapback is a separate aggregate acknowledgment cell:
- CKAggregateAcknowledgmentTranscriptCell, one child CKAggregateAcknowledgmentGradientBalloonView.
- CKTapbackPlatterView has five sublayers:
  - dot frame (-0.5,37.943,6,6);
  - tail frame (3.464,27.169,11,11);
  - circle frame (2.485,0,35,35);
  - full background (0,0,37.485,43.443);
  - inner circle (2.985,0.5,34,34).
- TapbackPlatterContentView and CKTapbackClassicView hold the 32x32 heart image.

## Demo structure

The demo renders one CKTapbackBadgeView as a subview of the normal bubble cell. Its blue shape is two joined oval CAShapeLayers plus a separate dot. It does not reproduce the native aggregate cell, the five-layer platter, mask path, corner radii, or compositing.

## Corrected claim

Only these are verified:
- badge frame 37.7x43.7 with relative bubble offset (-17,-27.8);
- heart image 32x32 at badge-relative (+4,+1.5);
- AX identifiers Sticker and heart_081 and the native label.

The platter renderer is NOT exact and is isolated to the fixture path. Production messages pass reaction nil, and applyReaction only applies when showsContextFixture is true. The production picker dismisses without applying.

## Preserved captures

- Native: 87-native-applied-tapback-hierarchy.txt, 87-native-applied-tapback.png, 87-native-applied-tapback-full.png, 87-native-tapback-layers.log.
- Demo: 88-tapback-exact.png, 88-demo-badge-exact.png, 88-exact-mask-test.log, 88-full-suite-exact-mask.log.
