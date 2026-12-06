# Checkpoint — context menu, native long press, spacing evidence

- HEAD: 3f5ac963bf5beb5455336995b264521d3f250d11.
- Uncommitted patch: 40-context-spacing-uncommitted-final.patch.
- testBubbleContextMenu passes; native long press measured at 0.325 s on CKTextBalloonView; demo attaches 0.325 s to the balloon.
- Context menu frames match native 05 capture; preview constants are fixture-only.
- Native populated Messages real-focus steady insets 385 open / 69 closed; demo fixture same bottoms; no inset logic changed.
- Presentation-layer transition capture is blocked: real native taps did not dismiss the keyboard; stale video recorder blocked recording.
- Tapbacks remain uncommitted/unaccepted and set aside.
