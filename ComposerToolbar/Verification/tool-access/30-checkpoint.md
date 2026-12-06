# Checkpoint — context menu and spacing evidence

- HEAD: 3f5ac963bf5beb5455336995b264521d3f250d11 (plus balloon committed).
- Uncommitted source/test patch: 30-context-spacing-uncommitted.patch.
- Simulator: 64A86C9F-43BB-4879-97AD-AE2208A7DC11, iOS 27.3.

## Text context menu

testBubbleContextMenu passes after moving the 0.325 s balloon long press to CKTextBalloonView. Standalone AX matches native capture:
Preview {{179,228.7},{207,54}}; BubbleContextMenu {{136,298.7},{250,188}}; Copy {{136,308.7},{250,42}}; picker {{10.9,145.6},{375.1,127.8}}; picker collection {{10.9,159.4},{375.1,64.3}}.
Preview constants are fixture-only and guarded by showsContextFixture; real bubbles use the actual balloon.
Limits: preview bubble is a plain renderer, Translate/Select/More are dismiss-only, and no native layout trace generalizes the preview formula.

Evidence: 20-context-menu-test.log, 20-context-menu-accessibility.txt, 20-context-menu-screenshot.png, 24-context-menu-verification.md, 31-native-longpress.log.

## Transcript bottom spacing

Native populated real-focus Messages (one message, keyboard open/closed): bottom inset 385/69, entry {{0,489},{402,57}} / {{0,805},{402,69}}.
Demo one-message real-focus XCUITest: bottom inset 385/69, latest cell {{0,228.667},{402,48}}.
Native and demo model insets change in one step, not intermediate samples; the 0.425 s native sample gap covers the system animation.
Unexplained demo 385 -> 405 after a populated send.
No inset logic changed.

Evidence: 27-native-populated-*; 28-native-inset-motion.txt; 29-demo-fixture-inset-test.log/trace; 25-inset-spacing.md.

## Tapbacks

Set aside. Badge/model changes remain uncommitted and unaccepted. Native evidence is still missing for badge diameter/tails/offsets, heart rendering, and AX label text. The crop confirms the white SF heart differs from the pink native heart.

## Probes / session

TraceProbe, menu probes, and evidence preserved. Xcode device session Native Spacing 2c left keyboard closed in Messages; no EndSession. Simulator use was serialized.
