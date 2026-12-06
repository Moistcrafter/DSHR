# Plus balloon (send menu) verification and fix

Date: 2026-12-06. Simulator: Recreation Verify 64A86C9F-43BB-4879-97AD-AE2208A7DC11, iOS 27.3 (24C5049d), 402x874 pt. Software keyboard forced visible (hardware keyboard disabled through the private SimDevice setHardwareKeyboardEnabled:keyboardType:error: host API); keyboard frame {{0,590},{402,226}}.

## Native evidence

- Real Messages app (com.apple.MobileSMS, pid 32030), reached through Xcode MCP device interaction. Real tap on messageBodyField, then real tap on plus at hitPoint {36,510}.
- Before plus tap: plus {{16,490},{40,40}}, field {{79,489.7},{262.7,40.3}}, keyboard {{0,590},{402,226}}.
- After plus tap, app alive; menu opened: Popover {{28,281},{320,456.6}} with 7 cells (Camera at y=302, 66 pt each). Hierarchy 10-native-messages-plus-open.hierarchy.txt; screenshot 10-native-messages-plus-open.png.
- TraceProbe native ChatKit with keyboard open (keyboard snapshot path bypassed for capture only) independently measured the same settled frame {{28,281},{320,456.333}}, plus {{16,490},{40,40}}; samples menu-native-open-samples.txt.
- Keyboard closed native/demo settled frame is {{28,389.333},{320,456.333}} (camera cell y=410.333); samples menu-native-closed-samples.txt.

## Native addresses

- 0x1d0af809c -[CKSendMenuPresentation _beginPopoverPresentationWithCompletion:]: sets anchorView as popover sourceView, applies chrome, calls _setIgnoresKeyboardNotifications: with the delegate answer at 0x1d0af826c, sets preferred transition from _popoverZoomTransitionIfEnabled, then presents the container.
- 0x1d08989ec -[CKChatSceneDelegate sendMenuPresentationShouldIgnoreKeyboardNotifications:] returns 1.
- 0x1d0d47648 -[CKMessagesController sendMenuPresentationShouldIgnoreKeyboardNotifications:] returns 1.
- 0x1d0898978 / 0x1d0d475c4 use the keyboard snapshot only when CKChatController.isKeyboardVisible.
- The demo was missing the _setIgnoresKeyboardNotifications:YES half of this contract. Its menu opened above the keyboard (top y=89.333) instead of centred on the plus anchor (top y=281).

## Fix

ComposerToolbar/Sources/ComposerUIKit.m, CKApplySendMenuPopoverChrome:

    [popover _setShouldHideArrow:YES];
    // CKChatSceneDelegate and CKMessagesController both return YES at 0x1d08989ec / 0x1d0d47648.
    [popover _setIgnoresKeyboardNotifications:YES];

Build: 11-build-popover-fix.log (exit 0, BUILD SUCCEEDED).

## After fix

| State | Plus anchor | Menu container | Camera cell |
| --- | --- | --- | --- |
| Keyboard open | {{16,490},{40,40}} | {{28,281},{320,456.333}} | {{28,302},{320,66}} |
| Keyboard closed | {{28,806},{40,40}} | {{28,389.333},{320,456.333}} | {{28,410.333},{320,66}} |

Open and closed now match native Messages ({{28,281},{320,456.6}} open; closed camera y=410.333). Evidence: 13-menu-open-accessibility.txt, 13-menu-closed-accessibility.txt, 13-menu-open-screenshot.png, 13-menu-closed-screenshot.png, menu-probe-demo-open-fixed-samples.txt, menu-probe-demo-closed-fixed-samples.txt.

## Presentation / dismissal timing

- Captured live presentation layers on the native TraceProbe menu: CALayer UIPacingAnimationForAnimatorsKey key=uiFractionalProgress dur=0.2000 tf=linear, opacity dur=0.2000 tf=linear, plus the glass material CASDFElementLayer match-* animations. The demo after fix has the same 0.2 s linear pacing/opacity set.
- First native menu view appears with full-screen {0,0,402,874} then settles to {28,281,320,456.333}; demo before/after also shows the full-screen to settled sequence in the sampled run.
- Popover dismissal duration measured from the live controller: -[UIPopoverPresentationController _dismissalAnimationDuration] = 0.3500 s (15-dismiss-duration.log).
- A real app tap outside the menu dismisses it (asserted in the repeatable tests). Frame-level dismissal layer sampling from inside an LLDB timer was not reliable (UIKit accepted the dismissal call but the presentation remained); this is recorded as a remaining measurement gap, not a behavior gap.

## Repeatable tests

xcodebuild test ... -only-testing:.../testComposer -only-testing:.../testSendMenuPlacementKeyboardClosed -only-testing:.../testSendMenuPlacementKeyboardOpen

Result: exit 0, TEST SUCCEEDED; testComposer 21.560 s, keyboard-closed 8.940 s, keyboard-open 11.475 s. Log 12-plus-menu-tests.log, bundle /tmp/sloplang-composer/PlusMenuTests.xcresult.
New assertions pin the plus frame (16,490,40,40), camera cell (28,302,320,66 open / 28,410.333,320,66 closed), keyboard presence, and dismissal by real outside tap.

## Demo isolation

Live LLDB on the rebuilt demo: count=538, no image path containing ChatKit or BubbleKit, NSClassFromString(@"CKChatController")=(null), NSClassFromString(@"CKBalloonView")=(null). Evidence 14-unloaded-check.log.

## Remaining gaps

- Native dismissal transition was not frame-sampled; only its 0.35 s duration and functional real-tap dismissal are measured.
- The native Messages plus tap does not crash; TraceProbe only needed a test-only bypass of requestShowKeyboardSnapshotForReason: because TestingSupport's keyboard snapshot SPI faults in the synthetic host. The bypass is not in the demo and no probe source was changed.
