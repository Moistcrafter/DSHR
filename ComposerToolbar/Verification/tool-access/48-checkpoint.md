# Checkpoint — context menu and spacing blocker

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11.
- Patch: 48-context-spacing-final.patch; no commit.
- testBubbleContextMenu passes; native long press 0.325 s matched on CKTextBalloonView.
- Context menu frames match native 05 capture; preview constants fixture-only.
- Native/demo populated steady bottom insets match 69/385; no inset logic changed.
- Presentation frames blocked: external touches are not delivered while LLDB is attached; the real tap applies only after detach.
- Tapbacks remain uncommitted/unaccepted and set aside.
