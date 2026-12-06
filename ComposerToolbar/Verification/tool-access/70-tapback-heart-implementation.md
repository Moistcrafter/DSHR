# Tapback heart — implemented from native geometry

## Native evidence (reference 07)

Hierarchy:
- Cell label: "Your iMessage, hello from reference, You loved this, 3:14 PM".
- Sticker badge: {{187.7,231.7},{37.7,43.7}}.
- Bubble: {{204.7,259.5},{181.3,47.1}}.
- Relative badge offset: x = 187.7 - 204.7 = -17.0; y = 231.7 - 259.5 = -27.8.
- NW blue mask: circle about 27 pt wide; blue bbox including tail/dot 42 x 48 pt.
- Pink heart bbox: x199..216, y242..256 = 18 x 15 pt.
- Tail lobe and separate dot occupy the lower-left of the 37.7 x 43.7 platter.

10x crops: 70-native-badge-10x.png (native), 70-demo-badge-10x.png (demo).

## Implementation

CKTapbackBadgeView:
- frame 37.7 x 43.7 pt;
- circle 27 x 27 at (9.3, 0.3);
- tail lobe 15 x 15 at (4.3, 27.3);
- dot 7 x 5 at (0.3, 38.3);
- heart label 18 x 15 at (11.3, 10.3);
- AX identifier Sticker, no label; cell carries the full label.

Cell layout: badge = (balloon.minX - 17, balloon.minY - 27.8, 37.7, 43.7).

Fixture timestamp is fixed to 3:14 PM so the cell label uses the same native time; the composed label contains U+202F before PM.

## Verified tree (70-tapback-heart-accessibility.txt)

- Cell {{0,228.7},{402,48}}, identifier transcriptMessage, label: "Your iMessage, hello from reference, You loved this, 3:14 PM".
- Sticker Other {{187.0,200.9},{37.7,43.7}}.
- Bubble child Other {{204.0,228.7},{182,48}}.
- Relative badge offset from bubble: (-17.0, -27.8), matching native.

Test testTapbackHeartFixture passes; capture 70-tapback-heart.png.

## Remaining visual differences

- The heart is rendered with the standard ❤️ emoji label; the native heart has a lighter pink/white drawing. Geometry is 18 x 15 but shading is not pixel-identical.
- The tail is composed of a circular lobe plus dot; native tail outline is a slightly more tapered lobe.
- Only .heart applies. Other picker cells are visual-only and dismiss without applying.

No native geometry claim is made for the non-heart reactions.
