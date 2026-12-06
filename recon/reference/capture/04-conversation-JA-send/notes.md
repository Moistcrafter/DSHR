# 04 — send + delivered state (JA)

- Interaction: tap sendButton at (348,826), wait 3 s, capture.
- Coordinates used: t 348 826 w 3.

## Hierarchy facts
- Transcript cells:
  - CKTranscriptMultilineLabelCell equivalent: StaticText label 'iMessage  Encrypted' at {16,170.7}.
  - StaticText label 'Today 3:14 PM' at {201,218.3}.
  - Outgoing balloon cell {{0,232},{402,40.3}} label 'Your iMessage, hello from reference, 3:14 PM'; inner Other identifier 'Sticker' {{204.7,232},{181.3,47.1}}; TextView identifier 'CKBalloonTextView' value 'hello from reference' hitPoint {295.3,252.2}.
  - Status cell: StaticText label 'Delivered' at {314,278.3,52,13.3} hitPoint {340,285}.
- MessageEntryView reset to empty placeholder 'iMessage'; messageBodyField no value.

## Observations
- Message delivered (iMessage), aligned right, blue bubble; status 'Delivered' under the bubble on the right.
- Delivered/read status appeared within the 3 s wait; no 'Read' state (recipient is not live).

## Runtime cell classes (lldb)
CKTranscriptBalloonCell (frame {0,102.333,402,40.333}) containing CKTextBalloonView > CKColoredBalloonView > CKBalloonView (ChatKit.CKBalloonLayer) > CKBalloonTextView; CKTranscriptMultilineLabelCell + CKTranscriptLegibilityLabel for 'iMessage Encrypted'; CKTranscriptLabelCell for 'Today 3:14 PM'; CKTranscriptStatusCell for 'Delivered'.

Files: hierarchy.txt, screenshot.png.
