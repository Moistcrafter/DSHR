# 05 — bubble context menu (long press ~1 s)

- Interaction: long-press the outgoing bubble at (295,252) for 1.0 s, capture.
- Coordinates used: t 295 252 1.0.

## Hierarchy facts
- Preview platter: Other label 'Preview' {{179,228.7},{207,54}} with the tapped bubble inside.
- Context menu collection at {{136,298.7},{250,188}}; rows (42 pt each):
  - 'Copy' (image doc.on.doc) hitPoint {261,329.7}
  - 'Translate' hitPoint {261,371.7}
  - 'Select' hitPoint {261,413.7} (image selection.pin.in.out)
  - 'More…' hitPoint {261,455.7} (image ellipsis.circle)
- Tapback picker shown simultaneously (this is the combined iOS 17+ presentation):
  - Other identifier 'TapbackPickerBalloonView' {{10.9,145.6},{375.1,127.8}};
  - CollectionView identifier 'TapbackPickerCollectionView', label 'Tapback Picker' {{10.9,159.4},{375,64.3}};
  - Cells + labels: 'heart'/'Heart' (43,191.6), 'thumbsUp'/'Thumbs up' (92,191.6), 'thumbsDown'/'Thumbs down' (141,191.6),
    'ha'/'Ha ha!' (190,191.6), 'exclamation'/'Exclamation mark' (239,191.6), 'questionMark'/'Question mark' (288,191.6),
    '😂'/'😂' (337,191.6), '❤️'/'❤️' (381.8,191.6);
  - Button label 'Add custom emoji reaction' (151,238) with image emoji.face.grinning.

## Observations
- Long press on an outgoing blue bubble opens both the tapback picker (above) and the action menu (below), exactly the new Messages interaction model.
- Menu item labels/titles: Copy, Translate, Select, More… .
- Tapback picker labels/titles: Heart, Thumbs up, Thumbs down, Ha ha!, Exclamation mark, Question mark, 😂, ❤️, Add custom emoji reaction.
- Received-bubble variant also captured (received-*): long press at (107,283) on the incoming gray bubble in conversation KB; menu is left-aligned (x=16) with the same labels Copy/Translate/Select/More… and the same tapback items. A notification-style banner 'Other' label '+1 (555) 564-8583 reacted with Heart' (runtime class CKAttributionViewAccessoryView) is part of that capture.

Files: hierarchy.txt, screenshot.png, received-hierarchy.txt, received-screenshot.png, received-hierarchy-attempt2.txt, received-screenshot-attempt2.png.
