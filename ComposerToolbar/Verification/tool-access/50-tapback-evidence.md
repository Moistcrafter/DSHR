# Tapback evidence — application removed from patch

No tapback application is accepted.

## Native applied-heart evidence (reference 07)

- Aggregate acknowledgment cell: {{0.0,231.7},{402.0,43.4}}.
- Sticker badge: {{187.7,231.7},{37.7,43.7}}.
- Bubble: {{204.7,259.5},{181.3,47.1}}.
- Status: {{0,305.8},{402,13.3}}.
- Cell label: "Your iMessage, hello from reference, You loved this, 3:14 PM".
- Badge X offset from bubble: 187.7 - 204.7 = -17.0.
- Badge Y offset from bubble: 231.7 - 259.5 = -27.8.
- Badge overlaps the bubble's top-left; it is not a 24 pt circle: blue-pixel bounding box above the bubble is x191..224, y232..259, 36 x 28 pt including the tail. The crop does not establish a 24 pt diameter.
- Heart rendering is a pink gradient attachment glyph, not the white SF Symbol used by the removed patch.

## Native code points

- -[CKAggregateAcknowledgmentTranscriptCell layoutSubviewsForAlignmentContents] at 0x1d0bdd014 uses CKUIBehavior messageAcknowledgmentTranscriptBalloonRelativePosition and parentSize/cumulative offsets to place the aggregate balloon.
- TapbackClassicView.configure(for:isSelected:) at 0x1d11f7744.
- TapbackViewUtils.view(for:isSelected:) at 0x1d0e893d4 selects Classic/Emoji/Sticker view classes.
- TapbackLegacyView.platterEdgeInsets at 0x1d0ddeb68 returns 1.0.

## Patch action

The badge/model/application hunks were removed:
- removed ConversationMessage.reaction and LocalConversation.setReaction;
- removed CKTapbackBadgeView (24 pt circle, white SF heart, two oval tails);
- removed cell badge layout offsets (+8.7, +3) and reaction AX label rewriting;
- removed overlay onReaction/applyReaction;
- picker cells are still visible as part of the native context-menu presentation, but selecting one now only dismisses. No reaction is applied.

Context menu test still passes after removal: 49-context-after-tapback-removal.log.

## Remaining

The badge frame/offsets and AX label are now documented, but exact heart asset, circle/tail path geometry, and aggregate-cell insertion remain unresolved. Tapback implementation is intentionally absent.
