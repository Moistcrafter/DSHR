# 07 — heart tapback applied

- Interaction: tap the 'heart' cell at (43,195) in the open picker; capture.
- Coordinates used: t 43 195 w 1.0.

## Hierarchy facts
- New Cell {{0,231.7},{402,43.7}} (aggregate acknowledgment cell) containing Other identifier 'Sticker' {{187.7,231.7},{37.7,43.7}} hitPoint {206.5,253.5} — the heart badge is above/left of the bubble.
- Bubble cell label became 'Your iMessage, hello from reference, You loved this, 3:14 PM'.
- Status cell still 'Delivered' at (340,312.5).
- Picker/menu dismissed.

## Observations
- Heart reaction renders as a small blue/white badge with two tails at the bubble's top-left for outgoing messages.
- AX exposes the badge as identifier 'Sticker' and the cell label appends 'You loved this'.
- Runtime classes for the badge: CKAggregateAcknowledgmentTranscriptCell > CKTapbackPlatterView > CKTapbackClassicView (heart_108 image).

Files: hierarchy.txt, screenshot.png.
