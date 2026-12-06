# Handoff — capability proof + plus balloon

Date: 2026-12-06 (America/Vancouver). Base commit: ca41f5cce01b4efe4d97468b5cc716a49533c33a. No commit made; all edits and evidence are left uncommitted for Codex.

## Completed and verified

1. Xcode build/install/launch on the sole designated simulator Recreation Verify (64A86C9F-43BB-4879-97AD-AE2208A7DC11, iOS 27.3 24C5049d).
   - Build exit 0, BUILD SUCCEEDED: 01-xcode-build.log.
   - Install exit 0; launch local.recovery.ComposerToolbar, PID 26575 live: 02-install-launch.log.
2. Real XCTest touch, keyboard input, AX capture.
   - With the software keyboard forced on (host private SimDevice setHardwareKeyboardEnabled:NO), XCTest found Keyboard {{0,590},{402,226}}, typed, and testComposer passed: 03-xcuitest-smoke-software-kb.log.
   - Fresh AX shows messageBodyField {{79,489.7},{262.7,40.3}} Keyboard Focused, add {{16,490},{40,40}}, Keyboard {{0,590},{402,226}}: 04-ax-typed-multiline.txt.
3. Live LLDB on native and standalone.
   - Native TraceProbe: CKChatController, CKMessageEntryView, CKTranscriptCollectionView read live; detached: 05-lldb-traceprobe.log.
   - Demo: ComposerRootController, CKMessageEntryView {{0,805},{402,69}}; detached: 05-lldb-demo.log.
4. IDA/ipsw.
   - IDA MCP: open scratch DB, execute_python Hex-Rays at 0x1d0b79e98 = -[CKMessageEntryView touchUpInsideSendButton:], close final lease; 09-mcp-proof.md.
   - Batch fallback: idat exit 0 on byte-identical scratch copy; 06-ida-selected-pseudocode.txt, 06-ida-db-sha256.txt.
   - ipsw dyld info --dylibs exit 0; ChatKit 1491.300.74, BubbleKit 1491.300.74; cache SHA-256 f1292a7a...; 07-ipsw-query.log.
5. File and git access.
   - HEAD ca41f5cc, 137 porcelain entries pre-existing, write/read probe OK: 08-rw-probe.txt.
6. MCP refresh.
   - Xcode workspace-OQCMKbYFXy, scheme ComposerToolbar, destination Recreation Verify; device session plus native Messages tap succeeded; 09-mcp-proof.md.
7. Plus balloon.
   - Native Messages real tap with keyboard open: Popover {{28,281},{320,456.6}}, plus {{16,490},{40,40}}, keyboard {{0,590},{402,226}}; 10-native-messages-plus-open.hierarchy.txt / .png.
   - Demo before fix: menu top y=89.333. Cause: missing _setIgnoresKeyboardNotifications:YES, which native CKChatSceneDelegate 0x1d08989ec and CKMessagesController 0x1d0d47648 both return 1 for.
   - Fix: ComposerToolbar/Sources/ComposerUIKit.m CKApplySendMenuPopoverChrome now calls [popover _setIgnoresKeyboardNotifications:YES].
   - Demo after fix: open {{28,281},{320,456.333}}, closed {{28,389.333},{320,456.333}}; matches native.
   - Presentation layers: 0.2 s linear UIPacingAnimationForAnimatorsKey/opacity; measured popover _dismissalAnimationDuration = 0.35 s.
   - Repeatable tests added in UITests/ComposerToolbarTests.swift; full suite 5/5 passed, exit 0; 16-full-uitest.log.
8. Demo isolation.
   - Live LLDB: count=538 images, no ChatKit/BubbleKit image, CKChatController and CKBalloonView classes nil; 14-unloaded-check.log.

## Uncommitted changes

- ComposerToolbar/Sources/ComposerUIKit.m (+3): private declaration and _setIgnoresKeyboardNotifications:YES.
- ComposerToolbar/UITests/ComposerToolbarTests.swift (+53): menu placement assertions; testSendMenuPlacementKeyboardClosed; testSendMenuPlacementKeyboardOpen.
- New evidence under ComposerToolbar/Verification/tool-access/ (00 through 16, probes and logs).
- Pre-existing deletions under recon/ and untracked evidence were not touched.

## Blocked / not verified (do not claim parity)

- Text context menu: no implementation exists in ComposerToolbar/Sources (no UIContextMenuInteraction or UIMenu). Native evidence exists in recon/reference/capture/05-bubble-context-menu. BLOCKED until a context-menu path is reconstructed.
- Tapbacks: no reaction model, picker, or applied-reaction rendering exists in Sources. BLOCKED.
- Exact animated transcript bottom spacing: demo uses updateInsets(top:bottom:) with computed values; no paired native/demo live frame capture after a send at the same clocks. NOT VERIFIED.
- Send spacing and brightness at layer handoff: demo has a throw animation, but no fresh native/demo presentation-layer capture for spacing/brightness in this pass. NOT VERIFIED.
- Exhaustive tail grouping: demo has only sender equality + abs(delta) <= 60 s (LocalConversation.isContiguous). Native also inserts status/timestamp items and other cell branches; these are not modeled. NOT VERIFIED.
- Outgoing tail absence at first visible send frame and mid-flight emergence: existing native/demo tail logs are static; no fresh frame-by-frame comparison in this pass. NOT VERIFIED.

## Next safe steps

1. Implement the text context menu with the exact native UIMenu actions and capture both native and demo AX at the same anchor.
2. Implement tapbacks and compare picker/reaction geometry and animation.
3. Capture native/demo transcript content-inset animation with the same keyboard/send clocks; compare bottom spacing.
4. Capture native/demo send presentation layers for spacing and brightness at handoff.
5. Extend the conversation item model for status/timestamp cells and test group tails across sender, 60 s boundary, and intervening items.
6. Frame-sample the send tail for the first visible frame and mid-flight.
