# 01 — conversation list

- Interaction: DeviceInteractionSynthesize with empty interactionCommand (no touch).
- Session key used at capture time: "ref-ui-capA"-era session (Messages Reference 2 was already gone; see REFERENCE-NOTES.md).
- App state: com.apple.MobileSMS, pid 2387; Application UI orientation Portrait; Window {{0,0},{402,874}}.
- Coordinates used: none (passive capture).

## Hierarchy facts
- NavigationBar identifier 'Messages'; StaticText label 'Messages' at {16,119.7}.
- CollectionView identifier 'ConversationList', label 'Conversations'.
- Cell 1: label '+1 (888) 555-1212, 12/31/00 ', frame {{0,168},{402,86.7}}, hitPoint {201.0,211.3}; contact photo button {26,188,45,45} (JA avatar).
- Cell 2: label '+1 (555) 564-8583, 12/31/00 ', frame {{0,254.7},{402,86.7}}, hitPoint {201.0,298.0}; contact photo (KB avatar).
- SearchField {28,808,346,28} placeholder 'Search', hitPoint {201,822}.

## Observations
- Two conversations, no message preview text rendered, date column shows 12/31/00, chevron.forward accessory on each row.
- Screenshot is 402x874 PNG (device points == captured pixels; 1x capture of a 3x device).

Files: hierarchy.txt, screenshot.png.
