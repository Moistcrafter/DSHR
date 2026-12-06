# ChatKit model recovery

Reference: ChatKit 1491.300.74.0.0, arm64, iOS Simulator 27.3, image UUID
F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA. These are control flow observations
from the preserved Mach-O at `recon/reference/binaries/ChatKit`. The raw
`models-disassembly/` exports were generated with
`ipsw macho disass <image> --force --no-color --vaddr <address>` or
`--symbol <symbol>`. The extracted image has external stub pointers that
ipsw cannot resolve without the shared cache. Indirect callees without a
resolved symbol are left unnamed below.

## Attachments and photo stacks

- `+[CKComposition(CKPhotoPicker) photoPickerCompositionWithMediaObjects:]`
  at `0x1d0d60d28` passes the input array and a nil subject to
  `[_CKQuickSendMediaComposition compositionWithMediaObjects:subject:]`. The
  base `CKMediaObject` category implementation at `0x1d0d5f990` allocates
  `CKComposition`, initializes it with nil text and the supplied subject,
  then returns `compositionByAppendingMediaObjects:`. The quick-send class
  dispatch is proven, but the code here does not establish which implementation
  that subclass resolves to.
- `+[CKComposition(UIPasteboard) mediaObjectFromPhotosAsset:completion:]`
  at `0x1d0a29568` asks the asset for `playbackStyle` and requests a Photos
  export with `exportRequestForAsset:error:` at `0x1d0a295d8`. It branches on
  a nonnil error result at `0x1d0a295f0`. On the path that continues at
  `0x1d0a29680`, the request receives `setVariant:`, complex asset resource
  bundling, and separate strip location, caption, and provenance options.
  Export is started through `exportWithOptions:completionHandler:` at
  `0x1d0a29828`. The exported block and the preference keys still need
  recovery before claiming parity with Photos export policy.
- `-[CKAggregateAttachmentMessagePartChatItem _generateMediaObjects]` at
  `0x1d0d4e080` calls `[self.IMChatItem aggregateAttachmentParts]`, then
  enumerates the parts in source order. At `0x1d0d4e180` it constructs an
  item for each part with the parent `maxWidth` in both width arguments,
  the parent `transcriptTraitCollection`, and false for `overlayLayout`.
  It appends each result and assigns the collected items via
  `setAggregateChatItems:` at `0x1d0d4e1d0`. The corresponding
  `mediaObjects` getter at `0x1d0d4e224` enumerates and copies its
  collections separately. This does not establish which messages the IM
  model initially chooses to aggregate.
- The aggregate class returns `CKTranscriptPhotoStackCell` at
  `0x1d0d4e54c` and `CKPhotoStackBalloonView` at `0x1d0d4e8d4`.
  Single attachments can choose a special balloon before reaching the
  general path at `0x1d0bf9bdc`, where the media object resolves
  `balloonViewClassForWidth:orientation:` using shared `previewMaxWidth`
  and the chat item's orientation.

## Video

- `-[CKMovieMediaObject balloonViewClass]` at `0x1d09c7b88` calls
  `previewBalloonViewClass` only for autoloop video with ready transfer
  data and no transcoder preview generation failure. Other branches
  converge at the superclass dispatch at `0x1d09c7be8`.
- This resolves the balloon selection condition only. Playback state,
  player reuse, and its interactions remain outside these exports.

## Reply and receipt

- `-[CKMessagePartChatItem isReply]` at `0x1d0c604d4` returns true
  when `threadIdentifier.length > 0` and `wantsOverlayLayout` is false.
  `threadIdentifier` at `0x1d0c60528` and `threadOriginator` at
  `0x1d0c60560` forward to the underlying `IMChatItem`.
- `-[CKMessageStatusChatItem statusType]` at `0x1d093b574` forwards
  directly to `[[self IMChatItem] messageStatusType]`. There is no
  local timestamp or flag test in that wrapper. The underlying status
  enum mapping and all read/delivered transitions still require evidence.
  The standalone app models a local receipt value and a local reply ID.
  Neither field claims IM transport or thread serialization equivalence.

## Typing

- `-[CKTypingChatItem indicatorLayer]` at `0x1d0bee0e0` returns the
  cached `_defaultIndicatorLayerImpl` if present. Otherwise it calls
  `+[CKTypingChatItem defaultIndicatorLayer]` and stores the result.
- The fit method at `0x1d0bee02c` writes the alignment insets only if
  the out pointer is nonnull. Each returned size axis computes
  `min(limit, max(defaultSize, defaultSize - largeBubbleFrame.size + indicatorLayer.bounds.size))`.
  The `defaultSize` and `largeBubbleFrame` helpers forward to
  `CKTypingIndicatorVisualConfiguration.platformConfiguration`.
  This verifies sizing logic only, independent of pulse timing and
  the delivery of typing events.
