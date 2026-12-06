# ChatKit transcript encryption glyph

Reference: arm64 ChatKit 1491.300.74, UUID F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA.

- `-[CKUIBehavior encryptedServiceIcon]` begins at `0x1d0a57000`. Its image construction branch calls `systemImageNamed:` at `0x1d0a57118` with the CFString at `0x2239d9010` (file offset `0xda3d18` in the preserved image). The CFString points to `0x1d137fcb9` (file offset `0xb2ccb9`), length 9. The bytes are `6c 6f 63 6b 2e 66 69 6c 6c 00`, or `lock.fill` followed by NUL.
- The same branch calls `transcriptRegularFont`, builds the symbol configuration with `configurationWithFont:scale:` and scale argument 1, then calls `imageWithSymbolConfiguration:`. See [constructor assembly](encrypted-service-icon.arm64.txt).
- `-[CKServiceChatItem _encryptionSubtext]` calls the icon getter at `0x1d0a030e4`. It calls `textAttachmentWithImage:`, then `attributedStringWithAttachment:`, and inserts the result at index 0 before applying `_subtextDefaultFontAttributes`. See [transcript call site](encryption-subtext.arm64.txt).

The [font getter](transcript-regular-font.arm64.txt) checks the preferred content size category, the user's font size, and custom accessibility font size and name. Its refresh path obtains `transcriptTextFontStyle` and calls `__ck_fontForStyle:weight:` at `0x1d0a4e7a4`. The [subtext attribute getter](encryption-subtext-font-attributes.arm64.txt) forwards to `transcriptRegularFontAttributes` on the shared behaviors.

Full font resolution, tint, and glyph baseline remain to be recovered and compared.
