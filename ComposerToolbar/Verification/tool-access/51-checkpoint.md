# Checkpoint — context menu verified, tapback application removed

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11.
- Patch: 51-context-clean.patch; no commit.
- testBubbleContextMenu passes after tapback application removal (49-context-after-tapback-removal.log).
- Native long press 0.325 s matched on CKTextBalloonView.
- Context menu frames match native 05 capture; preview constants fixture-only.
- Native/demo populated steady bottom insets match 69/385; presentation-frame capture is blocked by LLDB attach (real taps apply only after detach).
- Tapback application removed from patch. Picker remains UI-only and dismisses without applying. Documented native frame/offsets/AX in 50-tapback-evidence.md; heart/tail geometry still unresolved.
