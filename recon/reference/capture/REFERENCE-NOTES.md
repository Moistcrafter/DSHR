# Messages reference capture — running notes

Environment
- macOS, Xcode 27.3, iOS 27.3 simulator "AI AGENTS ONLY USE THIS", UDID 062704A2-4077-460B-89AC-EA3EA22B094D.
- App: com.apple.MobileSMS (real Apple Messages), process pid 2387, window 402x874 pt, Portrait.
- Runtime image (from lldb): /var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.3.5049.4.PwwoAF/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.3.simruntime/Contents/Resources/RuntimeRoot/Applications/MobileSMS.app/MobileSMS
- Tool: mcp__xcode__DeviceInteractionSynthesize (hierarchy + full-size PNG screenshot + logs per call).
- Screenshots were already PNG; each capture is copied as screenshot.png (402x874 px).

Session management (important failure)
- The supplied session key "Messages Reference" was already invalid when this run started ("Session not found"). Starting a session with that exact identifier was rejected as "currently in use or recently used".
- New sessions were created per step ("Messages Reference 2", "ref-ui-main", "ref-ui-s03"...). Sessions repeatedly died between tool calls (often within ~1 minute), and a dead session keeps the device "in use", so the next StartSession fails.
- Workaround used: EndSession the stale key (returns "Session doesn't exist anymore"), then StartSession with a new name and perform StartSession + DeviceInteractionSynthesize in the SAME run_code program. This made every capture reliable.
- Multiple DeviceInteractionSynthesize calls inside one program/session worked (used for 16's animation frames).

Capture log
01 conversation-list — empty interactionCommand. OK. Two rows: +1 (888) 555-1212 (JA) and +1 (555) 564-8583 (KB), date 12/31/00, no previews.
02 conversation-JA-open — tap (201,211). OK. Empty JA transcript; MessageEntryView at y=805; placeholder iMessage.
03 conversation-JA-typed — tap (210,826), type "hello from reference". OK. sendButton appears at (348.7,826). No software keyboard (hardware keyboard connected).
04 conversation-JA-send — tap (348,826), wait 3 s. OK. Outgoing blue bubble, status "Delivered", timestamp "Today 3:14 PM".
05 bubble-context-menu — long-press (295,252) 1.0 s. OK. Combined action menu (Copy/Translate/Select/More…) + tapback picker. Also captured received-bubble variant in KB (received-*).
06 tapback-picker — dismiss, double-tap (295,252). OK. Picker only (Heart, Thumbs up, Thumbs down, Ha ha!, Exclamation mark, Question mark, 😂, ❤️, Add custom emoji reaction).
07 tapback-applied — tap heart (43,195). OK. Heart badge above bubble; cell label "...You loved this"; still Delivered.
08 reply-inline — FAILED. Three horizontal swipe/drag attempts at y=283 produced no reply mode and no reply strip.
09 reply-sent — NOT CAPTURED (depends on 08). Folder contains only the failure note.
10 selection — OK via long-press + Select (261,459 on the shifted menu). Text selection with leading/trailing grabbers and edit menu Copy | Look Up | Translate (Previous/Next Page). Extra: "More…" enters message multi-select with Delete/Forward (select-mode-*).
11 swipe-left-time — FAILED. Two leftward swipe/drag attempts; no timestamps drawer.
12 conversation-KB-open — back (38,84) + tap second row (201,297). OK. KB conversation with received message, heart badge, spam warning + Report Spam.
13 keyboard-entry — PARTIAL/FAILED. Tap (210,826) in KB; no software keyboard (hardware keyboard connected), only AutoFill pill. Could not toggle hardware keyboard: AppleScript "A privilege violation occurred. (-10004)". No TCC dialog appeared.
14 expand-menu — PARTIAL. Long-press + (48,826) 1.0 s: blank half-screen sheet first (SheetGrabber, Half screen), retry after 2.5 s shows the Photos app drawer (6-photo grid). AX exposes no sheet children.
15 photo-library — OK (promoted from 14 retry). Photos drawer grid; hosted remotely (PhotosMessagesApp).
16 send-animation — PARTIAL. Four rapid frames around send in KB ("animation test"): pre-send, just-sent (no Delivered), +0.25 s, +1.2 s (Delivered). No screen recording available; frames substitute.

Failures summary
- Reply swipe (08) and reply-sent (09) not captured; no reply gesture could be synthesized, and no Reply item exists in the action menu.
- Swipe-left timestamps drawer (11) not captured.
- Software keyboard (13) not visible; hardware keyboard connected and the AppleScript toggle was denied (-10004 privilege violation).
- Session key "Messages Reference" from the task was dead on arrival; a new key was created and is reported at the end of this run.

Runtime introspection (lldb attach, pid 2387)
- Files: runtime/Messages-hierarchy-raw.txt (conversation KB, photo drawer open), runtime/Messages-tapback-menu-raw.txt (received bubble, context menu + tapback picker open), runtime/more-menu-probe-* (multi-select mode).
- Commands used:
  xcrun lldb --batch -p 2387 -o 'po [[[[UIApplication sharedApplication] keyWindow] rootViewController] _printHierarchy]' -o 'po [[[UIApplication sharedApplication] keyWindow] recursiveDescription]'

Main controller hierarchy for a conversation (verbatim, lldb _printHierarchy)
<CKMessagesController: 0x106264000>, state: appeared, view: <UIView: 0x10989c000>
   | <CKNavigationController: 0x106264c00>, state: appeared, view: <UILayoutContainerView: 0x1098c7200>
   |    | <CKConversationListCollectionViewController: 0x106163100>, state: disappeared, view: <UICollectionViewControllerWrapperView: 0x10989d880> not in the window
   |    | <CKNavigationController: 0x106265200>, state: appeared, view: <UILayoutContainerView: 0x109e5ea00>
   |    |    | <CKChatController: 0x1192f1800>, state: appeared, view: <CKGradientReferenceView: 0x117da7a00>
   |    |    |    | <CKTranscriptCollectionViewController: 0x109a76300>, state: appeared, view: <CKTranscriptCollectionView: 0x1095b9000>

Key frames (points)
- CKGradientReferenceView {0,0,402,874}; CKTranscriptCollectionView {0,0,402,874}; contentOffset {0,-157.333}, contentSize {402,244.667}, adjustedContentInset {157.333,0,392,0}.
- CKMessageEntryViewContainerView {0,0,402,874} (keyboard-avoiding, full screen overlay);
  CKMessageEntryView {0,482,402,57} in this dump (drawer open; without drawer it is {0,805,402,69});
  CKMessageEntryViewButtonContainerView {0,0,402,57}; ChatKit.CKGlassSendMenuButton {16,1,40,40} (plus image);
  CKMessageEntryClipView {68,0.667,318,40.333}; CKMessageEntryContentView {0,0,318,40.333};
  CKMessageEntryRichTextView {{11,0},{262.667,40.333}}; CKMaterialCloseButton {-12,-12,24,24} (alpha 0);
  CKGlassSendButton {273.667,6.333,38,28} (hidden when empty, arrow.up symbol);
  CKEntryViewButton {286,9.333,22,22} x2 (hidden) with CKEntryViewBlurrableButtonContainer children;
  CKProgressView {0,27.333,193.333,3} (alpha 0); CKAvatarButton {66.667,0,60,60}.
- Transcript cells: CKTranscriptMultilineLabelCell {0,13.333,402,26.333} (CKTranscriptLegibilityLabel 'iMessage Encrypted'); CKTranscriptLabelCell {0,54.333,402,13.333} ('Today 3:14 PM'); CKTranscriptBalloonCell {0,102.333,402,40.333} (CKTextBalloonView > CKColoredBalloonView > CKBalloonView > CKTextBalloonView, textView CKBalloonTextView {{9,0},{163.333,40.333}}); CKTranscriptReportSpamCell {0,158.667,402,70}; CKAggregateAcknowledgmentTranscriptCell {0,74.557,402,43.443} (CKTapbackPlatterView {0.181,0,37.485,43.443} > CKTapbackClassicView {1,1,32,32}); CKTranscriptStatusCell for the "Delivered" line.

Context menu / tapback picker runtime classes (received bubble long-pressed)
- _UIContextMenuContainerView {0,0,402,874} > _UIContextMenuPlatterTransitionView > _UIContextMenuView {16,343.667,250,188} > _UIContextMenuListView > UICollectionView {0,0,250,874}
  > _UIContextMenuCell (4 rows, y = 10, 52, 94, 136; each 250x42) > _UIContextMenuCellContentView {0,0,250,42} > UIImageView + UIStackView > UILabel.
  Row labels (verbatim): 'Copy' (y10), 'Translate' (y52), 'Select' (y94), 'More…' (y136).
- Presented controller: _UIContextMenuActionsOnlyViewController > view UIView {0,0,402,874}, presented with _UIContextMenuPreviewPresentationController.
- Tapback picker: CKTapbackPickerContainerAccessoryView (baseClass _UIContextMenuAccessoryView) {16,190.76,375.12,127.794}, anchor (0,1)
  > CKTapbackPickerBalloonParentView {0,0,375.12,127.794}
    > ChatKit.TapbackPickerMessageBalloonContainer; ChatKit.TapbackPickerBottomPileViewContainer;
      _TtC7ChatKit...TapbackPickerStrokeContainerView; ChatKit.TapbackPickerBalloonAccessoryView {0,0,375.12,127.794}
      > ChatKit.TapbackPickerPickerPillView {0,13.794,375.12,64.24}
        > ChatKit.TapbackPickerCollectionViewContainer > CKTapbackPickerCollectionView {0,0,375,64.333}
          > ChatKit.TapbackPickerCollectionViewCell (49x64.333 each; x = 7.667, 56.667, 105.667, 154.667, ...)
            > TapbackPickerCellBlurContainerView / TapbackPickerCellSelectionPlatter {2.667,10,44,44.333}
            > TapbackPickerMaterialCircleView {-10,-10,69,84.333} > SwiftUI _UIHostingView PlatterMaterialBackgroundView_
            > CKTapbackClassicView {2.667,10,44,44.333} (images heart_108, thumbsup_073, thumbsdown_069, haha-ENG_076, exclamation_076, question_066)
            > CKTapbackEmojiView {9,16.667,31,31} for 😂 / ❤️.
- Incoming tapback banner: CKAttributionViewAccessoryView (baseClass _UIContextMenuAccessoryView) {16,66,370,132}.

Balloon/expand menu controller classes (Photos drawer)
- CKAppCardContainerViewController > UIView {0,0,402,874} presented with _UIPageSheetPresentationController.
  Child: MSMessageExtensionBrowserViewController > _MSMessageExtensionRemoteViewController > _UISceneHostingViewController > _UISceneHostingView.
  Hosted scene: UIHostedScene-com.apple.mobileslideshow.PhotosMessagesApp (Photos remote UI).

Artifacts (all under recon/reference/capture/)
- 01-conversation-list/{hierarchy.txt,screenshot.png,notes.md}
- 02-conversation-JA-open/{hierarchy.txt,screenshot.png,notes.md}
- 03-conversation-JA-typed/{hierarchy.txt,screenshot.png,notes.md}
- 04-conversation-JA-send/{hierarchy.txt,screenshot.png,notes.md}
- 05-bubble-context-menu/{hierarchy.txt,screenshot.png,received-hierarchy.txt,received-screenshot.png,received-hierarchy-attempt2.txt,received-screenshot-attempt2.png,notes.md}
- 06-tapback-picker/{hierarchy.txt,screenshot.png,notes.md}
- 07-tapback-applied/{hierarchy.txt,screenshot.png,notes.md}
- 08-reply-inline/{hierarchy.txt,screenshot.png,hierarchy-attempt2.txt,screenshot-attempt2.png,hierarchy-attempt3.txt,screenshot-attempt3.png,notes.md}
- 09-reply-sent/notes.md (failure only)
- 10-selection/{hierarchy.txt,screenshot.png,hierarchy-press.txt,screenshot-press.png,select-mode-hierarchy.txt,select-mode-screenshot.png,notes.md}
- 11-swipe-left-time/{hierarchy.txt,screenshot.png,hierarchy-attempt2.txt,screenshot-attempt2.png,notes.md}
- 12-conversation-KB-open/{hierarchy.txt,screenshot.png,notes.md}
- 13-keyboard-entry/{hierarchy.txt,screenshot.png,notes.md}
- 14-expand-menu/{hierarchy.txt,screenshot.png,hierarchy-attempt2.txt,screenshot-attempt2.png,notes.md}
- 15-photo-library/{hierarchy.txt,screenshot.png,notes.md}
- 16-send-animation/{anim-0-pre,anim-1-send,anim-2,anim-3}-hierarchy.txt + -screenshot.png, notes.md
- runtime/Messages-hierarchy-raw.txt, runtime/Messages-tapback-menu-raw.txt, runtime/more-menu-probe-hierarchy.txt, runtime/more-menu-probe-screenshot.png

Not captured / open items
- Inline reply mode and a sent referenced reply (08/09).
- Per-message timestamps drawer (11).
- Software keyboard hierarchy/appearance (13) — hardware keyboard only.
- Mid-flight send animation frames faster than ~0.8 s (16).
- Actual CK class names for the Photos drawer's inner grid (remote process/UIHostedScene; AX exposes nothing).

Final session state
- Active interaction session key at end of run: "ref-ui-final" (created 16:24, still valid at 16:25 after two DeviceInteractionSynthesize calls; device UUID 062704A2-4077-460B-89AC-EA3EA22B094D).
- During the run the Messages app was found backgrounded on the Home screen once (springboard pid 2159); it was relaunched with:
  xcrun simctl launch 062704A2-4077-460B-89AC-EA3EA22B094D com.apple.MobileSMS  (returned pid 2387)
- Final verified state: com.apple.MobileSMS foreground, restored to conversation +1 (555) 564-8583, received 'hello from reference' + heart badge, sent 'animation test' + Delivered.
- Final evidence: runtime/final-state-hierarchy.txt, runtime/final-state-screenshot.png.
- Caveat: the earlier "Messages Reference" key was already invalid; reuse "ref-ui-final" if it is still alive, otherwise EndSession it and StartSession+interact in a single action (sessions in this environment expire quickly).
