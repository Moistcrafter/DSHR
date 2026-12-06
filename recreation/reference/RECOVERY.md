# ChatKit 1491.300.74 reference recovery — iOS 27.3 simulator runtime

Static reference recovery for the authorized CyberGym reconstruction. No app was launched or
installed on the simulator or device; everything below is static evidence from the designated
simulator runtime. The physical iPhone 16 Pro (iOS 27.3 / 24C5058a) was dropped from scope per
the lead's priority update.

## 1. Reference identity

| field | value |
|---|---|
| Runtime root | `/private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.3.5049.4.7ZN019/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.3.simruntime` |
| OS | iPhone OS 27.3, ProductBuildVersion **24C5049d**, SystemImageID 4A88C15A-143E-4F9E-8F22-C9CF534019E4 |
| SDK | iphonesimulator27.3.internal, DTSDKBuild **24C5048a**, DTXcode 2700 / 27A225b |
| dyld cache | `Contents/Resources/RuntimeRoot/System/Library/Caches/com.apple.dyld/dyld_sim_shared_cache_arm64` (+ `.01`, `.atlas`, `.map`) |
| Cache UUID | **A874D6E0-171C-34A2-888D-655843BBC398** (subcache .01: 40D35108-D10E-3E0B-98DB-23EF3E1BB747) |
| Cache platform | iOsSimulator, OS 27.3, 1775 images, 3 GB shared region at 0x1C0000000 |
| ChatKit image | `/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit` (in cache; **not** present in the framework directory) |
| ChatKit version | 1491.300.74.0.0 (LC_SOURCE_VERSION); CFBundleVersion 1491.300.74; CFBundleShortVersionString 5.0 |
| Image UUID | **F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA** |
| Architecture | arm64 (AARCH64 / ARM64) |
| Bundle id | com.apple.chatkit |
| Platform string | DTPlatformName iphonesimulator, DTPlatformVersion 27.3, MinimumOSVersion 27.3 |

Note: the task brief said the image is in `Contents/Resources/RuntimeRoot/usr/lib/dyld_sim`.
That file is the standalone 703,328-byte dyld binary. The shared cache that actually contains
ChatKit is under `System/Library/Caches/com.apple.dyld/`.

**No dSYM exists** anywhere in the runtime, and the cache contains **no local symbols**
(`ipsw` reports "cache does NOT contain local symbols"); symbol names come from the public/
private symbol table, stub islands and ObjC metadata.

## 2. Extractions, hashes

Two extractions were made. Both are valid byte images of ChatKit but keep cache-space pointers,
so neither can be class-dumped standalone; class dumps must run against the DSC path.

```bash
RT="/private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.3.5049.4.7ZN019/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.3.simruntime"
DSC="$RT/Contents/Resources/RuntimeRoot/System/Library/Caches/com.apple.dyld/dyld_sim_shared_cache_arm64"
IMG=/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit

# A) ipsw raw carve (24,751,288 bytes)
ipsw dyld extract "$DSC" "$IMG" -o /tmp/chatkit-recovery2
shasum -a 256 /tmp/chatkit-recovery2/ChatKit
# 2940282f9293d552a6830143984a39350c4c3d68614778dc9192a3eea6d2bac6

# B) Apple dsc_extractor split (24,387,584 bytes)
ipsw dyld split "$DSC" -x /Applications/Xcode-27.3.0-Beta.2.app -o /tmp/ck-split
shasum -a 256 /tmp/ck-split/System/Library/PrivateFrameworks/ChatKit.framework/ChatKit
# 626a493e64f16b77239ee9049f4636dfa0c66ce1029beee4ff5bf3d7bf7afbc7
```

Mach-O facts (both images): dylib, arm64, LC_BUILD_VERSION platform iOsSimulator / minOS 27.3 /
SDK 27.3 / tool ld (27200); LC_UUID F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA; LC_SOURCE_VERSION
1491.300.74.0.0; 224 load commands. LC_SYMTAB has 108,926 entries: 102,864 local, 2,684 external,
3,378 undefined, plus 11,508 indirect symbols. 174 linked-library load entries (IMFoundation,
IMCore, IMSharedUtilities, IMSharedUI, Photos, PhotosUI, PhotosUIPrivate/PhotosUICore, Contacts,
ContactsUI, QuickLook, WebKit, SafariServices, AVFoundation, AudioToolbox, EventKitUI, MediaPlayer,
BiomeStreams, …).

Bundle payload: `Assets.car` 66,951,720 bytes; `companionmessagesd` 109,504 bytes; sounds
(MessageListen*.caf, Pop.m4r, Slam.m4r), default.metallib, 60+ l10n folders, Metadata.appintents.
The ChatKit Mach-O itself is only in the cache.

## 3. ObjC metadata inventory

All commands and the local tool patch are recorded in `raw/00-commands.txt`.

- `ipsw` 3.1.748 panics on iOS Simulator caches in `CacheImage.slidePointer` (nil
  `cache.SlideInfo`) and later in ObjC stub generation. A locally built patched ipsw
  (source at /tmp/ipsw-src) guards every nil `SlideInfo` and returns the address unchanged
  (simulator caches are pre-bound). This is the only tool change; it does not alter parsed
  metadata.
- `/tmp/ckdump` is a small Go helper built in the ipsw module. It opens the in-cache image with
  `dyld.Open` + `Image.GetMacho`, then emits every class/category method with **raw type
  encoding, IMP VM address, ivars, properties and superclass**.

Inventory (ChatKit image):

| metric | count |
|---|---|
| ObjC classes | 1,520 |
| ObjC categories | 130 |
| ObjC protocols | 520 |
| CK* classes in-image | 1,090 (+2 IM* classes) |
| CK*/IM* instance methods | 29,249 |
| CK*/IM* class methods | 1,631 |
| CK*/IM* ivars | 5,265 |
| CK*/IM* properties | 8,599 |

Raw artifacts (all under `recreation/reference/raw/`):

| file | contents |
|---|---|
| `00-reference-facts.txt` | condensed identities, hashes, counts |
| `00-commands.txt` | exact commands and patch note |
| `00-image-*.txt`, `00-linked-dylibs.txt` | file/hash/build/UUID/linked libraries |
| `chatkit-all-objc.txt` | ipsw class-dump, all classes (3.3 MB) |
| `ChatKit-CK-IM.meta.txt` | CK*/IM* classes + 130 categories, raw encodings + IMPs (2.9 MB) |
| `ChatKit-CK-IM.hierarchy.txt` | every CK*/IM* @interface with superclass/protocols |
| `ChatKit-categories.verbose.txt` | readable category dump with C signatures/addresses |
| `core-classes.verbose.txt` | readable C headers + addresses for 31 core classes |
| `hierarchy-chains.txt` | ancestry + method/ivar counts for key classes |
| `disasm-*.txt` | annotated ARM64 disassembly (22 methods, see §5) |
| `disasm-calls-summary.txt` | selector/class-call summary per disassembly |
| `feature-selectors.txt`, `entrypoints.tsv` | feature selector index and curated entry points |
| `data-model-selectors.tsv` | 473 send/receipt/edit/unsend/reply/tapback selectors on conversation, composition, chat-item, media and IM model classes |
| `ChatKit-Assets-colors.json/.tsv` | 153 colour records (79 names × appearances) |
| `ChatKit-Assets-images-relevant.txt` | 283 balloon/ack/tapback/menu/entry image names |
| `class-names-from-strings.txt`, `selectors-from-strings.txt` | string-table cross-check |

## 4. Class hierarchy (exact, iOS 27.3)

```
CKChatController -> CKCoreChatController -> CKScrollViewController -> CKViewController -> UIViewController
CKCoreChatController -> CKScrollViewController -> CKViewController -> UIViewController
CKTranscriptCollectionViewController -> CKViewController -> UIViewController
CKMessageEntryView -> UIView
CKMessagesController -> UISplitViewController
CKMessagesSceneDelegate -> CKSceneDelegate -> NSObject
CKChatInputController -> NSObject
CKSendMenuViewController -> UIViewController
CKSendMenuPresentation -> NSObject
CKTapbackPickerViewController -> UIViewController
CKMessageEditingViewController -> UIViewController
CKConversation -> NSObject
CKComposition -> NSObject
CKBalloonPluginManager -> NSObject
CKMediaObjectManager -> NSObject
CKTranscriptChatItemRules -> IMTranscriptChatItemRules
CKMessagePartChatItem -> CKBalloonChatItem -> CKChatItem -> NSObject
CKAssociatedMessageChatItem -> CKChatItem -> NSObject
CKAggregateAcknowledgmentChatItem -> CKAssociatedMessageChatItem
CKMessageAcknowledgmentChatItem -> CKAssociatedMessageChatItem
CKAcknowledgmentGlyphView -> UIView (subclasses: CKHeart/CKThumbsUp/CKThumbsDown/CKHa/CKExclamation/CKQuestion/CKEnglishHa)
CKBalloonView -> CKBalloonImageView -> UIView
CKMessageEntryContentView -> UIScrollView
CKMessageEntryTextView -> EMKTextView (superclass lives outside ChatKit)
CKTranscriptCollectionView -> CKEditableCollectionView -> UICollectionView
CKThrowAnimationManager -> NSObject
CKImpactEffectManager -> NSObject
```

Not present under the names in the brief (current equivalents):
`CKMessageEntryViewInputController` -> **CKChatInputController**;
`CKMessagesNavigationController` -> **CKNavigationController**;
`CKTapbackView` -> **CKTapbackClassicView / CKTapbackLegacyView / CKTapbackEmojiView /
CKTapbackStickerView** (Swift base `_TtC7ChatKit11TapbackView`);
`CKTapbackChatItem` -> **CKMessageAcknowledgmentChatItem / CKAggregateAcknowledgmentChatItem**;
`CKConversationListController` -> **CKConversationListCollectionViewController**.
`CKMessagePartChatItem`, `CKAssociatedMessageChatItem`, `CKAcknowledgmentGlyphView`,
`CKTranscriptChatItemRules`, `CKMediaObjectManager`, `CKSendMenuViewController`,
`CKMessageEditingViewController` all exist.

`CKChatController` conforms to 65 protocols, including `CKMessageEntryViewDelegate`,
`CKSendAnimationManagerDelegate`, `CKThrowAnimationManagerDelegate`, `CKChatInputControllerDelegate`,
`CKTapbackPickerViewControllerDelegate`, `UIContextMenuInteractionDelegate`,
`CKChatControllerSendMenuDelegate`, `CKMessageEditingViewControllerInteractionDelegate`,
`CKInlineReplyInteractionDelegate`, `UIImagePickerControllerDelegate`,
`PHPicker...`-adjacent `PHPhotoLibraryChangeObserver`, `QLPreviewControllerDelegate`.

## 5. CKChatController construction and lifecycle (static ARM64)

Annotated disassembly (ipsw symbol cache `A874D6E0-…a2s`) was captured for:

| method | IMP address | raw file |
|---|---|---|
| `-[CKChatController initWithConversation:]` | **0x1d08eebfc** | `disasm-CKChatController-initWithConversation.txt` |
| `-[CKChatController viewDidLoad]` | **0x1d08f1b00** | `disasm-CKChatController-viewDidLoad.txt` |
| `-[CKChatController viewWillAppear:]` | **0x1d08f3c74** | `disasm-CKChatController-viewWillAppear.txt` |
| `-[CKChatController setConversation:forceReload:]` | **0x1d08f0e10** | `disasm-CKChatController-setConversation-forceReload.txt` |
| `-[CKCoreChatController initWithConversation:]` | **0x1d0bcba54** | `disasm-CKCoreChatController-initWithConversation.txt` |
| `-[CKCoreChatController viewDidLoad]` | **0x1d0bcbfbc** | `disasm-CKCoreChatController-viewDidLoad.txt` |
| `-[CKCoreChatController setConversation:forceReload:]` | **0x1d0bccec4** | `disasm-CKCoreChatController-setConversation-forceReload.txt` |
| `-[CKMessageEntryView initWithFrame:…translationLanguage:]` | **0x1d0b74ab4** | `disasm-CKMessageEntryView-initWithFrame.txt` |
| `-[CKMessageEntryView touchUpInsideSendButton:]` | 0x1d0b79e98 | `disasm-CKMessageEntryView-touchUpInsideSendButton.txt` |
| `-[CKMessageEntryView glassSendButton]` | 0x1d0b80f48 | `disasm-CKMessageEntryView-glassSendButton.txt` |
| `-[CKMessagesController showConversation:animate:]` | 0x1d0d43dc8 | `disasm-CKMessagesController-showConversation-animate.txt` |
| `-[CKSendMenuViewController initWithPresentationContext:]` | 0x1d0f01c10 | `disasm-CKSendMenuViewController-initWithPresentationContext.txt` |
| `-[CKSendMenuViewController viewDidLoad]` | 0x1d0f021bc | `disasm-CKSendMenuViewController-viewDidLoad.txt` |
| `-[CKChatInputController showPhotosBrowserCollapsingEntryField:]` | 0x1d0c1b7e8 | `disasm-CKChatInputController-showPhotosBrowserCollapsingEntryField.txt` |
| `-[CKChatInputController showFunCamera:]` | 0x1d0c1ba80 | `disasm-CKChatInputController-showFunCamera.txt` |
| `-[CKChatInputController didSelectPlugin:]` | 0x1d0c25e28 | `disasm-CKChatInputController-didSelectPlugin.txt` |
| `-[CKChatInputController presentSendMenuForAppCardOverseer…]` | 0x1d0c1f894 | `disasm-CKChatInputController-presentSendMenu.txt` |
| `-[CKChatController _showPhotoPickerWithSourceType:]` | 0x1d0bd72bc | `disasm-CKChatController-showPhotoPickerWithSourceType.txt` |
| `-[CKMessageEditingViewController initWithTransitionContext:conversation:]` | 0x1d0b2ee64 | `disasm-CKMessageEditingViewController-initWithTransitionContext.txt` |
| `-[CKConversation sendMessage:newComposition:]` | 0x1d0a37870 | `disasm-CKConversation-sendMessage-newComposition.txt` |
| `-[CKConversation editMessageItem:partIndex:withNewComposition:]` | 0x1d0a37bd4 | `disasm-CKConversation-editMessageItem.txt` |
| `-[CKCoreChatController sendComposition:]` | 0x1d0bcc74c | `disasm-CKCoreChatController-sendComposition.txt` |
| `-[CKCoreChatController sendTapback:chatItem:isRemoval:]` | 0x1d0fab6e4 | `disasm-CKCoreChatController-sendTapback-chatItem.txt` |

### `-[CKChatController initWithConversation:]` (0x1d08eebfc)

- Calls `objc_msgSendSuper2` with selector **`initWithConversation:`** on the CKCoreChatController
  superclass (the first `bl j__objc_msgSendSuper2`), then zeroes the
  `_keyboardSnapshotReason` ivar (`_OBJC_IVAR_$_CKChatController._keyboardSnapshotReason`).
- Consults `IMFeatureFlags` → `+sharedFeatureFlags`, `-isEnhancedLandscapeEnabled`,
  `-isNonBlockingAttachmentSendEnabled`, `-supportsFoundInSuggestions`.
- Allocates/inits and installs the coordinator: class ref `_ptr.CKChatControllerCoordinator`,
  selector `initWithChatController:`, then `setCoordinator:`.
- Creates three `CKScheduledUpdater` instances (`initWithTarget:action:`, 3×) and sets
  `typingUpdater:`, `autorotationUpdater:`, `displayModeProvider:` (class refs
  `CKScheduledUpdater`, `CKTranscriptNavigationBarTitleDisplayModeProvider`).
- Sets `setTargetFirstResponder:`, `setUpdateSynchronouslyIfPossible:`, `setDelegate:`.
- Registers **24** notification observers via `NSNotificationCenter.defaultCenter` /
  `addObserver:selector:name:object:`.
- Calls `_updateRecipientCapabilities`; uses `CKUIBehavior +sharedBehaviors`.
- Constructors called directly: CKChatControllerCoordinator, CKScheduledUpdater,
  CKTranscriptNavigationBarTitleDisplayModeProvider (CKUIBehavior is a shared singleton).

### `-[CKChatController viewDidLoad]` (0x1d08f1b00)

- Calls `super viewDidLoad` (CKCoreChatController viewDidLoad, which itself creates the
  transcript collection view controller; see CKCore dump).
- Drives the notification banner stack: `notificationBannerView`, `notificationBannerType`,
  `setNotificationBannerView:`, `setNotificationBannerType:`,
  `_updateNotificationBannerOfType:show:`, `waitingForCloudBanner`,
  `unexpectedlyLoggedOutBanner`, `_chatShowsAccountRegistrationFailureBanner`.
- Registers trait changes: `registerForTraitChanges:withHandler:` with
  `CKSystemUserInterfaceStyleTrait` / `CKTranscriptBackgroundActiveTrait`;
  `setOverrideUserInterfaceStyle:`.
- Touches `transcriptNavigationBarController`, `macToolbarController`,
  `updateActiveEntryViewPositioningGuide`, `setEntryViewPositioningGuideProvider:`,
  `setInitialComposition:`, `initialLayoutComplete`, `CKBalloonPluginManager`,
  `CKEntryViewPositioningGuideProvider`.

### `-[CKChatController viewWillAppear:]` (0x1d08f3c74)

- `navigationController`, `navigationBar`, `currentNavigationBarBasedOnSizeClass`,
  `chatControllerViewWillAppear:` (super), `CKTranscriptNavigationBarController`,
  `setScrollEdgeAppearance:` with `theme.standardAppearance`,
  `showOrHideAcceptedContactBannerIfNeeded`, `endHoldingScrollGeometryUpdatesForReason:`,
  `setNeedsLayout`, `CKPerfSignpost`.

### `-[CKChatController setConversation:forceReload:]` (0x1d08f0e10)

- Updates `chat`, `conversation`, `inputController`/`inputViewController`,
  `inlineReplyController`, `messageEditingViewController`, `transcriptNavigationBarController`,
  `guid`; calls `chatControllerSetConversation:`, `unregisterChatForScreenTime:`,
  `shouldPresentBlockingDowntimeViewController`, checks `isShowingLockoutView` and
  `isContactLimitsFeatureEnabled`; uses `CKKeyboardContentViewController`.

### `-[CKCoreChatController initWithConversation:]` (0x1d0bcba54)

- Builds `view` (copy), reads `windowScene`, `traitCollection`, `theme`,
  `transcriptBackgroundColor`, `systemTraitsAffectingColorAppearance`;
  `registerForTraitChanges:withHandler:` with `CKTranscriptBackgroundActiveTrait`;
  installs `CKGradientReferenceView` and `CKScheduledUpdater`
  (`setRefreshServiceForSendingUpdater:`), `CKUIBehavior +sharedBehaviors`.

### `-[CKCoreChatController viewDidLoad]` (0x1d0bcbfbc)

- Creates/uses `collectionViewController` (CKTranscriptCollectionViewController), calls
  `_markAsReadIfNecessary`, `_registerSendProgressDelegate`, `_deregisterSendProgressDelegate`,
  `setViewIsVisible:`, `resume`, `_previewDispatchCache` (CKPreviewDispatchCache),
  `CKScrollViewAnimationProperties`, `fullScreenBalloonViewController`, `macToolbarController`.

## 6. Feature entry points (address = IMP VM addr in ChatKit)

### Balloon / send-menu expansion
| symbol | address |
|---|---|
| `CKChatController -messageEntryViewPlusButtonHit:` | 0x1d091b650 |
| `CKChatInputController -didSelectPlugin:` | 0x1d0c25e28 |
| `CKChatInputController -presentSendMenuForAppCardOverseerWithAppCardViewController:presentationStyle:` | 0x1d0c1f894 |
| `CKChatInputController -_presentSendMenuForAppCardContentViewController:appCardPresentationStyle:` | 0x1d0c25874 |
| `CKChatInputController -sendMenuViewController:didSelectExtensionIdentifier:` | 0x1d0c23eb0 |
| `CKSendMenuViewController -initWithPresentationContext:` | 0x1d0f01c10 |
| `CKSendMenuViewController -viewDidLoad` / `-viewWillAppear:` | 0x1d0f021bc / 0x1d0f022cc |
| `CKSendMenuPresentation -_layoutFullScreenSendMenuView` / `-_cleanUpSendMenuPresentation` | 0x1d0af8a24 / 0x1d0af7b38 |
| `CKBalloonPluginManager +sharedInstance` / `-visiblePlugins` / `-allPlugins` | 0x1d09d8eac / 0x1d09dd8a0 / 0x1d09dd2b0 |

### Long-press, context menu and photo attachment picker
| symbol | address |
|---|---|
| `CKChatController -_showPhotoPickerWithSourceType:` | 0x1d0bd72bc |
| `CKMessagesController -presentPhotoPicker:` | 0x1d0d46b80 |
| `CKChatInputController -showPhotosBrowser` | 0x1d0c1b79c |
| `CKChatInputController -showPhotosBrowserCollapsingEntryField:` | 0x1d0c1b7e8 |
| `CKChatInputController -showFunCamera:` | 0x1d0c1ba80 |
| `CKChatInputController -showPhotosExtension` | 0x1d0c1b750 |
| `CKTranscriptCollectionViewController -collectionView:contextMenuConfigurationForItemsAtIndexPaths:point:` | 0x1d0e28a5c |
| `CKTranscriptCollectionViewController -_prewarmTapbackPickerAssetsIfNecessary` | 0x1d0a85454 |
| `CKFullScreenBalloonViewControllerPhone -_presentTapbackPickerIfNeeded` | 0x1d0cb1ac8 |

Outside ChatKit: the photo-library picker is `PHPickerViewController` (PhotosUI); the camera
path uses `UIImagePickerController` (UIKit). `_showPhotoPickerWithSourceType:` drives
`CKAdaptivePresentationController` + `presentViewController:fromViewController:presentationHandler:dismissalHandler:animated:completion:`.

### Entry bar and send button
| symbol | address / encoding |
|---|---|
| `CKMessageEntryView -initWithFrame:marginInsets:…translationLanguage:` | 0x1d0b74ab4 / `@124@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16{UIEdgeInsets=dddd}48B80B84B88B92@96B104B108B112@116` |
| `CKMessageEntryView -glassSendButton` | 0x1d0b80f48 / `@16@0:8` |
| `CKMessageEntryView -touchUpInsideSendButton:` | 0x1d0b79e98 / `v24@0:8@16` |
| `CKMessageEntryView -sendButtonEnabled` / `-_shouldEnablePlusButton` / `-pluginButtonsEnabled` | 0x1d0b7c47c / 0x1d0b7bfbc / 0x1d0b7cc34 |
| `CKChatController -_conversationCanSendComposition:error:` | 0x1d08f11b4 / `B32@0:8@16^@24` |
| `CKCoreChatController -sendComposition:` | 0x1d0bcc74c |
| `CKConversation -sendMessage:newComposition:` | 0x1d0a37870 / `v28@0:8@16B24` |
| `CKComposition -initWithText:subject:` | 0x1d0d5e904 / `@32@0:8@16@24` |

`CKMessageEntryView initWithFrame…` calls `CKMessageEntryContentView`, `CKGlassSendButton`,
`CKEntryViewButton`, `CKAudioRecorder`; adds 10 subviews, 6 `addTarget:action:forEvents:`,
and 5 notification observers.

### Send animation
| symbol | address |
|---|---|
| `CKChatController -shouldUseThrowAnimationForComposition:` | 0x1d08f9c6c |
| `CKChatController -setupThrowBalloonsInSendAnimationContext:` | 0x1d0a7fcac |
| `CKThrowAnimationManager -init` / `-currentContext` / `-animator` | 0x1d0cffd4c / 0x1d0d02170 / 0x1d0d02184 |
| `CKThrowAnimationManager -_makeAndShowSendAnimationContainerView` | 0x1d0d003f0 |
| `CKThrowAnimationManager -__setupThrowFramesUsingSendAnimationContainerView:` | 0x1d0d009a8 |
| `CKImpactEffectManager -playUndoSendAnimationForChatItem:` | 0x1d0b02200 |
| `CKSendAnimationContainerView`, `CKSendAnimationContext`, `CKSendAnimationSupplementaryViews` | classes |

### Tapback
| symbol | address |
|---|---|
| `CKCoreChatController -sendTapback:chatItem:isRemoval:` | 0x1d0fab6e4 |
| `CKCoreChatController -sendStickerTapback:mediaObject:parentMessagePartChatItem:` | 0x1d0bd0430 |
| `CKChatInputController -sendMessageAcknowledgment:forChatItem:` (category `IMChat (CKAdditions)`) | 0x1d0c43780 |
| `CKFullScreenBalloonViewControllerPhone -_presentTapbackPickerIfNeeded` | 0x1d0cb1ac8 |
| `CKTapbackPickerViewController` (class) | n/a |
| `CKMessageAcknowledgmentChatItem`, `CKAggregateAcknowledgmentChatItem` | classes |

### Reply / edit / unsend
| symbol | address |
|---|---|
| `CKChatController -inlineReplyControllerForChatItem:` | 0x1d0cc0770 |
| `CKConversation -editMessageItem:partIndex:withNewComposition:` | 0x1d0a37bd4 / `v40@0:8@16q24@32` |
| `CKMessageEditingViewController -initWithTransitionContext:conversation:` | 0x1d0b2ee64 / `@32@0:8@16@24` |
| `CKMessageEditingViewController -viewDidLoad` / `-setConversation:` | 0x1d0b2ef98 / 0x1d0b313ec |
| `CKChatController -_retractionActionForChatItem:` (unsend action) | 0x1d088ccf4 |
| `CKChatController -retractScheduledChatItem:` | 0x1d0cc07e0 |
| `CKChatController -_deleteActionForChatItem:shouldUseTopMostChatItemIfAggregateChatItem:` | 0x1d088ddf8 |
| `CKChatController -undo:` | 0x1d0f59dc4 |
| `CKTranscriptCollectionViewController -_resendMessageRetractionForChatItem:` | 0x1d0ab5888 |

### Typing
| symbol | address |
|---|---|
| `CKChatController -updateTyping` | 0x1d091c2cc |
| `CKChatController -setTypingUpdater:` | 0x1d0935fd0 |
| `CKTranscriptCollectionViewController -_animateAvatarFromGroupTypingIndicatorToIncomingCell:` | 0x1d0aa9578 |

## 6b. Data-model selectors (send / receipts / edit / unsend / reply / tapback)

Full filtered index: `raw/data-model-selectors.tsv` (473 rows, class/kind/selector/type
encoding/IMP for CKConversation, CKComposition, CKChatItem subclasses, CKMediaObject(Manager),
CKConversationListCollectionViewController, CKTranscriptChatItemRules and the IM model classes
that ChatKit categories extend).

| class | selector | encoding | IMP |
|---|---|---|---|
| CKConversation | `sendMessage:newComposition:` | `v28@0:8@16B24` | 0x1d0a37870 |
| CKConversation | `messageWithComposition:` | `@24@0:8@16` | 0x1d0a36470 |
| CKConversation | `editMessageItem:partIndex:withNewComposition:` | `v40@0:8@16q24@32` | 0x1d0a37bd4 |
| CKConversation | `canSendComposition:error:` | `B32@0:8@16^@24` | 0x1d0a35e94 |
| CKConversation | `shouldSendReadReceipts` / `setSendReadReceipts:` | `B16@0:8` / `v20@0:8B16` | 0x1d0a31fb4 / 0x1d0a31fe8 |
| CKConversation | `initWithChat:` | `@24@0:8@16` | 0x1d0a2d7a4 |
| CKComposition | `initWithText:subject:` | `@32@0:8@16@24` | 0x1d0d5e904 |
| CKComposition | `messageWithGUID:superFormatText:superFormatSubject:fileTransferGUIDs:mediaObjects:balloonBundleID:payloadData:messageSummaryInfo:` | `@80@0:8@16@24@32@40@48@56@64@72` | 0x1d0d634b4 |
| CKComposition | `compositionByAppendingMediaObject:` / `mediaObjects` | `@24@0:8@16` / `@16@0:8` | 0x1d0d5fa08 / 0x1d0d60098 |
| CKMediaObjectManager | `+sharedInstance` / `-mediaObjectWithData:UTIType:filename:transcoderUserInfo:` | `@16@0:8` / `@48@0:8@16@24@32@40` | 0x1d0cd0570 / 0x1d0cd111c |
| IMChat (CKAdditions category) | `sendTapback:forChatItem:` | `@32@0:8@16@24` | 0x1d0c43824 |
| IMChat (CKAdditions category) | `sendMessageAcknowledgment:forChatItem:` | `@32@0:8q16@24` | 0x1d0c43780 |
| IMChat (CKAdditions category) | `__ck_sendReadReceipts` / `__ck_setSendReadReceipts:` | `B16@0:8` / `v20@0:8B16` | 0x1d0b830dc / 0x1d0b8316c |

Chat-item hierarchy relevant to tapback/reply: `CKBalloonChatItem -> CKChatItem`,
`CKMessagePartChatItem -> CKBalloonChatItem`, `CKAssociatedMessageChatItem -> CKChatItem`,
`CKMessageAcknowledgmentChatItem -> CKAssociatedMessageChatItem`,
`CKAggregateAcknowledgmentChatItem -> CKAssociatedMessageChatItem`.
`IMMessage`, `IMMessageItem`, `IMFileTransfer`, `IMChat`/`IMChatRegistry` are **not** ChatKit
classes; they live in IMCore/IMSharedUtilities and are only extended by ChatKit categories
(`IMChat (CKAdditions)`, `IMMessage (CKAdditions)`, `IMChatRegistry (CKAdditions)`).

## 7. Selector corrections vs research/messages

Full table: `recreation/reference/SELECTOR-CROSSCHECK.md`. 132 selectors are referenced/
declared by the probes. **85 exist in ChatKit** (classes or categories); **47 do not** and belong
to IMCore / IMSharedUtilities / StatusKit / UIKit (verified by `ipsw dyld search objc` over the
cache; owner column in the table).

Key results (all encodings verified against the dump — no argument-count changes in the core
ChatKit surface):

- `CKMessageEntryView` initializer used by `main.m` is **exact**:
  `@124@0:8{CGRect…}16{UIEdgeInsets…}48B80B84B88B92@96B104B108B112@116` at 0x1d0b74ab4.
  A second overload with `shouldAllowImpact:` also exists.
- `glassSendButton`, `touchUpInsideSendButton:`, `composition`, `setComposition:`,
  `setDelegate:`, `messageEntryViewPlusButtonHit:` all present with unchanged signatures.
- `CKComposition -initWithText:subject:` present (0x1d0d5e904); `text`/`subject` properties present.
- `CKIMSimulatedChat -initWithIncomingIDs:outgoingID:messageIDOffset:service:` present
  (0x1d0bc5bd4, `@48@0:8@16@24Q32@40`); `CKIMDaemonController +beginSimulatingDaemon` present
  (0x1d0af391c). `CKIMDaemonController` has no instance `-beginSimulatingDaemon`; the probe
  correctly sends the class selector.
- `CKMessagesSceneDelegate -scene:willConnectToSession:options:` present (0x1d0d53798,
  `v40@0:8@16@24@32`); `CKMessagesController -showConversation:animate:` present at 0x1d0d43dc8.
- `CKConversation -initWithChat:` (0x1d0a2d7a4), `-messageWithComposition:` (0x1d0a36470) and
  `-sendMessage:newComposition:` (0x1d0a37870) match; `-initWithConversation:` is not a
  CKConversation selector (it exists on CKChatController/CKCoreChatController and others).
- `CKChatController -_conversationCanSendComposition:error:` (0x1d08f11b4) and
  `-shouldUseThrowAnimationForComposition:` (0x1d08f9c6c) exist with the probe's assumed shapes.
- Names that no longer exist (current equivalents in §4): `CKMessageEntryViewInputController`,
  `CKMessagesNavigationController`, `CKTapbackView`, `CKTapbackChatItem`,
  `CKConversationListController`.
- Probe-local helper `runDemo` is the only selector that belongs to the probe itself; the other
  46 absent selectors are genuine external-framework APIs (IMCore, IMSharedUtilities, StatusKit,
  UIKit) that the probe calls by name or resolves with `NSClassFromString`/`dlsym`.
- The 47 absent selectors include: `sharedRegistry`, `_setSimulatedChats:`,
  `setChatItemRulesClass:`, `balloonPluginForBundleID:`, `insertPlugin:`,
  `setPluginEnabled:identifier:`, `serviceWithInternalName:`, `beginSimulatingDaemon` (IMCore/
  IMSharedUtilities); `_flagsForTypingIndicatorMessage:`, `canSend`, `canSendMessage:`,
  `canSendTransfer`, `hasMoreMessagesToLoad`, `setHasHadSuccessfulQuery:`,
  `_isSMSSatelliteService`, `_isSatelliteServiceActive` (IMCore); `_setMessageID:`,
  `_copyPreservingDeliveryFlags`, `setTimeRead:`/`setTimeDelivered:`, `timeRead`,
  `messageID`, `flags`/`setFlags:` (IMSharedUtilities/IMCore item classes);
  `_registerForDelegateCallbacksIfNecessary`, `allStatusSubscriptions`,
  `personalStatusSubscription(WithCompletion:)`, `statusSubscriptionForHandle:`,
  `subscriptionDaemonConnectionDidDisconnect/Interrupt:` (StatusKit);
  `setPreferredMenuMaterial:` (UIKit `_UIContextMenuStyle`); `navigationItem` (UIKit).
  Their exact IMP addresses live outside ChatKit and are listed with owners in the
  cross-check Markdown.

## 8. Named colours (Assets.car)

Full dump: `raw/ChatKit-Assets-colors.json` (per-appearance RGBA) and
`raw/ChatKit-Assets-colors.tsv` (153 rows). 79 unique names, up to four appearances each
(light/default, UIAppearanceDark, UIAppearanceHighContrastAny, UIAppearanceHighContrastDark).
Examples (hex is RGBA, 8-bit; original floats retained in the JSON):

| name | light | dark |
|---|---|---|
| CKBlueBalloonColor0 | #5AC8FAFF | #409CFFFF |
| CKBlueBalloonColor1 | #0088FFFF | #0091FFFF |
| CKGreenBalloonColor0 | #53E678FF | #30DB5BFF |
| CKGreenBalloonColor1 | #34C759FF | #34C759FF |
| CKMessageAcknowledgmentGrayColor | #80FFFFFF (gray gamma 22; one component) | same |
| CKMessageAcknowledgmentRedColor | #FA5E96FF | same |
| CKReplyBlueBalloonColor | #007AFF66 | #007AFF6B |
| CKReplyGrayBalloonColor | #00000033 | #FFFFFF38 |
| CKReplyGreenBalloonColor | #A3E7B4FF | #0D5216FF |
| CKSystemBlueColor | #0088FFFF | — |
| CKNavBarGrayColor | #858F99FF | — |
| EntryFieldButtonColor | #858E99FF | — |

`CKReplyGrayBalloonColor`, `CKReplyBlueBalloonColor` and the high-contrast variants are the
relevant dark-mode-dependent colours for reply bubbles; balloon fill colours are
`CKBlueBalloonColor0/1`, `CKGreenBalloonColor0/1`, `CKGrayBalloonColorLightMode`,
`CKBusinessGrayBalloonColor0/1`, `CKEmergencyGrayBalloonColor0/1`, `CKReply*BalloonColor`.
Relevant balloon/ack/tapback image names are in `raw/ChatKit-Assets-images-relevant.txt`
(283 names); binary image payloads were not extracted.

## 9. Unknowns / gaps

- **No dSYM and no local symbols** in the simulator cache. Function bodies are recovered as
  ARM64 disassembly only — no Hex-Rays/IDA pseudocode was produced in this pass. Calls and
  constructors were read from annotated `objc_msgSend` stubs, not from decompiler output.
- **No runtime observation**: apps were not launched on the designated simulator or the device
  (another agent owns them), so no view-hierarchy capture, LLDB inspection or runtime colour
  sampling was performed.
- The iPhone 16 Pro physical build (24C5058a) was not analyzed; all results are for the
  simulator runtime build 24C5049d / SDK 24C5048a.
- Swift-only classes are visible as `_TtC7ChatKit…` names but were not enumerated with
  `swift-dump`; only ObjC metadata and ObjC-visible Swift classes are covered.
- Category methods with unreadable/empty type encodings are still listed by the ckdump helper
  (selector + IMP) but some omit `types=`; the readable category dump is in
  `raw/ChatKit-categories.verbose.txt`.
- Assets.car images were catalogued (names, sizes, hashes in the JSON) but not exported to PNG.
- No entitlement, sandbox or signing analysis was performed for ChatKit; StatusKit access in
  the probe is patched at runtime, not recovered here.
- The ipsw patch and the ckdump Go helper are local tooling, not part of the reference artifact.
