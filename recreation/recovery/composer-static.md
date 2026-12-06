# Composer and attachment input recovery

Reference is the arm64 iOS 27.3 simulator ChatKit 1491.300.74 image
(`F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA`). The preserved
`recon/reference/binaries/ChatKit` has SHA-256
`2940282f9293d552a6830143984a39350c4c3d68614778dc9192a3eea6d2bac6`.
This pass did not load the framework or start a simulator.

The bounded exports in [composer-disassembly](composer-disassembly) use
`ipsw macho disass --quiet --vaddr ADDRESS --count COUNT --no-color`.
Branch targets are annotated with exact-address local symbols from
`ipsw macho info --symbols`. Unresolved branch targets stay numeric. Some
exports intentionally extend past the initial method into related callbacks.

## Plus interactions and Photos

- `-[CKMessageEntryView plusButtonLongPressed:]` at `0x1d0b79920`
  checks recognizer state against 1 (began) at `0x1d0b7996c`, then checks
  for an optional input delegate policy method. When implemented, it calls
  `shouldLaunchPhotosAppForPlusButtonLongPressInMessageEntryView:` at
  `0x1d0b799b0` and bypasses dispatch if false. The dispatch passes the
  entry view and recognizer's view to
  `messageEntryView:didLongPressPlusButton:` at `0x1d0b79a08`. A byte
  flag gates `selectionChanged`, flag clear, and `userInteractionEnded`
  at `0x1d0b79a30–0x1d0b79a3c`.
- `-[CKChatInputController shouldLaunchPhotosAppForPlusButtonLongPressInMessageEntryView:]`
  at `0x1d0c257ac` calls `isShowingAppCardForExtensionIdentifier:`
  through `0x1d0c257e0`, then returns the inverse at `0x1d0c25814`.
  `messageEntryView:didLongPressPlusButton:` at `0x1d0c24f60` asks
  its delegate to end deferral of the system navigation pop gesture and tail
  calls `showPhotosExtension` at `0x1d0c24f94`. The latter calls
  `showPluginWithExtensionIdentifier:` at `0x1d0c1b784`.
- The long press extension path differs from the similarly named legacy
  `showPhotosBrowser` at `0x1d0c1b79c`. The latter evaluates
  `!isAccessibilityPreferredContentSizeCategory` and passes it to
  `showPhotosBrowserCollapsingEntryField:`. In
  `_loadPhotosBrowserCollapsingEntryField:` at `0x1d0c1b560`, a
  nonzero instance slot enters a cleanup path that unloads browser switcher
  remote controllers and clears the switcher/current input controller.
  The non-MVS branch from `0x1d0c1b634` uses
  `existingPhotoBrowserViewController` if nonnil, otherwise creates a
  controller via `photosBrowserViewControllerWithPluginPayloads:` with
  a nil payload. It sets itself as send delegate, installs the controller's
  balloon plugin, creates the input wrapper using
  `initWithViewController:identifier:`, installs its view as drag target,
  and calls `setInputViewVisible:YES entryFieldCollapsed:<argument> animated:YES`
  at `0x1d0c1b70c`. The MVS branch omits the stock setup and logs a
  different path.
- `-[CKChatController messageEntryViewPlusButtonHit:]` at
  `0x1d091b650` calls
  `_beginDeferringSystemNavigationPopGestureForPlusButton` at `0x1d091b6b4`.
  This method does not itself present a menu. The
  `CKSendMenuPresentation beginPresentationWithCompletion:` routine at
  `0x1d0af7f18` checks an existing state slot, sets it to 1 from
  zero, obtains presenter traits, creates a completion and calls
  `_beginPopoverPresentationWithCompletion:` at `0x1d0af7fc4`.
  Its completion sets state to 2 at `0x1d0af8008` before forwarding.
- The runtime Photos drawer is hosted below `CKAppCardContainerViewController`
  through `MSMessageExtensionBrowserViewController`, with the grid in a
  Photos extension scene. The local standalone app card uses a Photos
  framework data source. The remote scene's internal hierarchy was not part
  of the reference capture.

## Send preparation

- `-[CKChatController messageEntryViewSendButtonHit:]` at
  `0x1d091ab08` checks `effectPickerWindow` at `0x1d091ab5c`.
  With a picker window already present, it branches around ordinary send
  preparation. Otherwise it dismisses through the Catalyst input presenter
  or shared effect presenter, then calls
  `compositionWithAcceptedAutocorrection:` at `0x1d091ac4c`.
- `-[CKChatController setupThrowBalloonsInSendAnimationContext:]` at
  `0x1d0a7fcac` extracts messages, a quick-reply enable bit/rect/snapshot,
  an audio source rect/pill snapshot, and the behind-glass container. It
  passes all of them to
  `_makeThrowBalloonsForSendAnimationInContainerView:forSendingMessages:shouldUseQuickReplySourceRect:quickReplySourceRect:quickReplySnapshotView:audioMessageSourceRect:audioRecordingPillViewSnapshot:`
  at `0x1d0a7fd90`. The result becomes
  `throwBalloonViewAttributesCollection` on the context at `0x1d0a7fda4`.
  The bounded continuation shows selection of the first transcript part
  via `__ck_indexesOfPartsOfMessages:`; a more specific audio/view-class
  predicate takes a separate `_audioMessageThrowBalloonsForSendingMessages:`
  branch at `0x1d0a80084`.

## Measured views

- [Runtime composer tree](../../recon/reference/capture/hierarchy-mount.txt)
  shows `CKMessageEntryView > CKMessageEntryClipView >
  CKMessageEntryContentView > CKMessageEntryRichTextView`. At 402 pt width
  the clip frame is `(80, 0.6667; 294, 40.3333)` relative to the entry.
  Text frame is `(11, 0; 238.6667, 40.3333)` relative to the clip.
  `CKGlassSendMenuButton` is `(28, 1; 40, 40)` in its sibling button
  container. The [typed-state capture](../../recon/reference/capture/03-conversation-JA-typed/notes.md)
  places Send at `(329.7, 812; 38, 28)` in window coordinates.
- The [photo drawer capture](../../recon/reference/capture/15-photo-library/notes.md)
  records `(8, 544.3; 386, 321.7)` and six photos in three columns.
  The standalone card uses those geometry measurements at the capture screen
  size. UIKit glass rendering, button colors, animation constants, the
  Photos extension hierarchy and system service actions need independent
  runtime comparisons.
