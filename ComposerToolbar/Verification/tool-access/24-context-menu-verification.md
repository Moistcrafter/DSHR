# Text context menu — implementation evidence

Date: 2026-12-06. This patch is uncommitted. Fixture-only constants are isolated under --fixture-context-message; real messages still use the actual balloon frame.

## Native reference (already captured)

From recon/reference/capture/05-bubble-context-menu/hierarchy.txt, outgoing blue text bubble:

- Preview platter: {{179.0,228.7},{207.0,54.0}} label Preview.
- Context menu collection: {{136.0,298.7},{250.0,188.0}}.
- Rows (42 pt): Copy {{136.0,308.7},{250.0,42.0}}, Translate {{136.0,350.7},{250.0,42.0}}, Select {{136.0,392.7},{250.0,42.0}}, More… {{136.0,434.7},{250.0,42.0}}.
- Tapback picker balloon: {{10.9,145.6},{375.1,127.8}}.
- Picker collection: {{10.9,159.4},{375.0,64.3}} label Tapback Picker.
- Heart cell center (43,191.6); rows continue at 49 pt spacing.
- Custom emoji button center (151,238).
- Long-press interaction in the reference capture used 1.0 s.

## Standalone after implementation

testBubbleContextMenu (real XCUITest long press, fixture scenario) passed. Its AX tree:

- Preview {{179.0,228.7},{207.0,54.0}} identifier Preview.
- BubbleContextMenu {{136.0,298.7},{250.0,188.0}}.
- Copy {{136.0,308.7},{250.0,42.0}}; Translate/Select/More… at the same native rows.
- TapbackPickerBalloonView {{10.9,145.6},{375.1,127.8}}.
- TapbackPickerCollectionView {{10.9,159.4},{375.1,64.3}}.
- heart button {{20.9,169.5},{44.0,44.0}} identifier heart.

Evidence: 20-context-menu-test.log, 20-context-menu-accessibility.txt, 20-context-menu-screenshot.png.

## Scope and limits

- This proves the standalone opens and matches the native menu/picker frames for the one captured outgoing bubble.
- The preview platter is rendered as a dark rounded backing plus a plain blue preview bubble; it is not yet the native balloon/tail renderer.
- Copy writes UIPasteboard and dismisses. Translate, Select, and More… dismiss only; they are not implemented native actions.
- The preview formula is fixture-only (constants 179,228.7,207,54) and guarded by showsContextFixture. Real messages keep the actual balloon until a native layout trace supplies a general rule.
- The visible tapback picker is part of the native long-press presentation, but applying a tapback is NOT accepted yet. The badge/model patch is uncommitted and set aside pending native evidence for press duration, badge geometry, tail offsets, heart rendering, and AX labels.
- Native live measurement on the populated Messages conversation: CKTextBalloonView has an enabled UILongPressGestureRecognizer with minimumPressDuration 0.325 s (plus a disabled 0.5 s recognizer); the cell/collection also carry 0.5/0.1 s recognizers. The demo now attaches the long press to the balloon at 0.325 s, matching the enabled native balloon recognizer. The reference interaction itself used a 1.0 s press. Evidence: 31-native-longpress.log.
