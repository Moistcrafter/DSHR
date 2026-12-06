# 10 — selection mode (text selection)

- Goal: long-press then choose Select; capture selection handles/menu.
- Successful interaction: long press at (295,280) 1.0 s, then tap 'Select' at the menu row (261,459); capture.
- Coordinates used: t 201 600 (dismiss), t 295 280 1.0 (menu), t 261 459 (Select).
- Note: menu Y positions shift depending on whether the tapback picker is presented; on the successful attempt the menu rows were Copy {353.7} / Translate {395.7} / Select {437.7} (hitPoints 374.7 / 416.7 / 458.7).

## Hierarchy facts (selection state)
- CKBalloonTextView is Keyboard Focused, and gets child Other identifier '_UITextSelectionRangeAdjustmentContainerView' {213.7,259.7,163.3,40.3}.
- Grabbers: Other 'com.apple.text.grabber.leading' {218.7,268.7,16.5,22} hitPoint {226.9,279.7};
           Other 'com.apple.text.grabber.trailing' {370.7,268.7,16.5,22} hitPoint {378.9,279.7}.
- Edit menu (separate window): CollectionView {{97.8,305.7},{258,44}} with MenuItems:
  'Copy' (135.8,327.7), 'Look Up' (214.3,327.7), 'Translate' (306.3,327.7); plus 'Previous Page' (84.8,327.7) and 'Next Page' (369.8,327.7) buttons.

## Extra evidence
- hierarchy-press.txt / screenshot-press.png: menu open right before tapping Select (rows at Y 353.7/395.7/437.7/479.7).
- select-mode-hierarchy.txt / select-mode-screenshot.png: alternate message-level selection entered via long-press → 'More…': Cell becomes Selected, top-right 'Cancel' button, bottom toolbar Buttons 'Delete' (52,822) and 'Forward' (350,822).

## Observations
- 'Select' selects the balloon's text (word-level handles + Copy/Look Up/Translate edit menu), not the whole message.
- First attempt tapped Translate because the menu had shifted 42 pt; a Translate popover ('Translate This Message' / 'Translate Conversation') opened and was dismissed.

Files: hierarchy.txt, screenshot.png, hierarchy-press.txt, screenshot-press.png, select-mode-hierarchy.txt, select-mode-screenshot.png.
