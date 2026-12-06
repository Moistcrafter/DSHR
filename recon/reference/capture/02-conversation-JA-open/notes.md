# 02 — conversation JA opened

- Interaction: tap hitPoint (201, 211) on the first conversation row (JA, +1 (888) 555-1212), then capture.
- Coordinates used: t 201 211.

## Hierarchy facts
- NavigationBar 'Messages': BackButton {16,62,44,44} hitPoint {38,84}; Contact photo {171,62,60,60} hitPoint {201,92};
  ConversationTitle {107.3,117,187.3,32.3} label '+1 (888) 555-1212' hitPoint {201,133.2}.
- MessageEntryView at frame {{0,805},{402,69}} (bottom of screen), hitPoint {201,839.5}.
  - Button label 'add' {28,806,40,40} hitPoint {48,826}.
  - TextField identifier 'messageBodyField' {91,805.7,238.7,40.3} placeholderValue 'iMessage', Keyboard Focused, hitPoint {210.3,825.8}.
  - No sendButton in this capture (empty text).
- CollectionView identifier 'TranscriptCollectionView', label 'Messages'; no message cells yet (conversation was empty).

## Observations
- Conversation opened to an empty transcript (only date/status separators absent).
- Placeholder shows "iMessage" (iMessage conversation, not SMS).
- No software keyboard is rendered even though the field is Keyboard Focused — the simulator has "Connect Hardware Keyboard" enabled.

## Runtime controller chain (captured later via lldb, see runtime/*.txt)
CKMessagesController > CKNavigationController > CKChatController (view CKGradientReferenceView) > CKTranscriptCollectionViewController (view CKTranscriptCollectionView, frame {0,0,402,874}); CKConversationListCollectionViewController remains as a sibling/previous column, state disappeared.

Files: hierarchy.txt, screenshot.png.
