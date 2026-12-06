# Post-removal regression and isolation

Date: 2026-12-06.

- Full ComposerToolbarUITests suite: 8/8 passed, exit 0, TEST SUCCEEDED. 52-full-suite-after-removal.log.
- testBubbleContextMenu passed after removing tapback application.
- testComposer, testComposerFitsMultilineDraft, both send-menu placement tests, both inset-motion tests, and transcript drag test all passed.
- Live LLDB on the rebuilt demo with --capture-composer: 538 loaded images, no image path containing ChatKit or BubbleKit, NSClassFromString(@"CKChatController")=nil, NSClassFromString(@"CKBalloonView")=nil. 53-unloaded-after-removal.log.
- No further source changes were made after the tapback application removal. The current patch is still 51-context-clean.patch.
