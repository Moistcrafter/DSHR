# Composer attachment reference

Reference: ChatKit 1491.300.74, iOS 27.3 simulator build 24C5049d, arm64,
image UUID F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA, SHA-256
2940282f9293d552a6830143984a39350c4c3d68614778dc9192a3eea6d2bac6.
The simulator was the 402-point-wide Recreation Verify device. The probe in
`recreation/lldb/TraceProbe.m`, launched with `-stageReferenceFile`, appends
a 20-byte `public.zip-archive` with `CKMediaObjectManager` and `CKComposition`.
No message is sent. The capture and view hierarchy are in
`recreation/evidence/runtime/composer-attachment/`.

The visible preview is a horizontal balloon containing the system ZIP icon,
the filename and `ZIP Archive · 20 bytes`. On this device its staged image is
226 × 90.333 points. It is inside the text layout fragment, followed by an
editable line; the entry content is 294 × 134.333 points. The clear button
exists in the hierarchy but has alpha 0 in this unselected state. It is not a
separate 155-point photo shelf and there is no divider.

Hex-Rays for `-[CKMessageEntryRichTextView composeImageForTransferGUID:traitCollection:]`
(0x1d09bc0d4) calls the media object's
`composeImagesForEntryContentViewWidth:traitCollection:gradientReferenceView:`
(0x1d08c3fbc). That method constructs the appropriate balloon view, sets its
orientation and corner radius, hides the tail and controls, sizes it using
`CKUIBehavior` and snapshots it. `CKAttachmentBalloonView` creates Link
Presentation file metadata from the media object's file name, UTI, transfer
size and thumbnail (0x1d09cdee0). `CKStagedImageTextAttachment` supplies an
image view to the text layout system. These are observations for this build;
deletion, multiple attachments, images and light mode remain to be captured
before claiming parity.

Selecting the attachment's one-character range in the reference text view shows
the standard blue text-selection highlight and handles around the balloon; it
does not reveal a remove button. Deletion must follow text editing and synchronize
the staged transfer list. The selected-state capture is
`recreation/evidence/runtime/composer-attachment/zip-selected.png`.

The same probe's `-stageReferencePhoto` path stages a 320 × 200-point image.
The resulting landscape image is approximately 226 × 141 points, rounded and
embedded in the same editable text layout, with no separate remove button. The
capture is `/tmp/sloplang-reference-photo.png`. The recovered
`-[CKImageBalloonView sizeThatFits:textAlignmentInsets:tailInsets:]`
(0x1d098760c) uses the image's natural size and scales it to fit the supplied
width and height when either limit is exceeded. The supplying height limit and
other image orientations still need verification.

The reconstruction now inserts photos into its editable text layout. On the
same simulator, `photo-reconstruction.png` shows the 320 × 200 fixture after
scaling, with the composer height including its empty text line; the matching
reference capture is `photo-reference.png`. Deleting a selected photo removed
the preview and disabled Send (`photo-deleted.png`). Undo restored the photo
and Send (`photo-undo.png`), but the restored attributed string lacked the
synthetic newline that follows a newly inserted attachment. Undo layout and
mixed/multiple attachments therefore remain unverified, and parity is not
claimed. These checks used a temporary debug-only staging method, removed from
the source afterward; they did not send a message.

A later mixed ZIP and photo capture (`mixed-reference.png`) shows both
attachments and the trailing line at a 280-point entry height. On this
simulator `-[CKUIBehavior entryViewMaxHeight]` returned CGFLOAT_MAX. The
reconstruction now grows for attachment drafts (`mixed-reconstruction.png`),
although the ZIP background remains visibly darker than the reference.

In the stock reference, deleting the selected attachment leaves its following
newline and Send remains available; undo restores the attachment before that
same newline. The reconstruction now leaves the newline intact and counts it
as text only while its attachment is absent. A mixed-file deletion and undo in
the reconstruction restored both attachment characters and their separators.
This supersedes the preceding note about the missing newline. Neither capture
sent a message; light mode and exact colors remain to be compared.
