# 13 — keyboard entry (software keyboard NOT VISIBLE)

- Interaction: tap messageBodyField at (210,826) in the KB conversation, wait 1.2 s, capture.
- Coordinates used: t 210 826 w 1.2.

## Hierarchy facts
- TextField 'messageBodyField' Keyboard Focused, placeholderValue 'iMessage'; MessageEntryView {{0,805},{402,69}}.
- No Keyboard / Key / keyboard window elements exist in the hierarchy; the input assistant window is at {{0,874},{402,270}} with identifier 'SystemInputAssistantView' (offscreen).
- Screenshot shows an 'AutoFill' pill above the + button and no software keyboard.

## Observations / failure
- The simulator has a hardware keyboard connected, so the software keyboard never appears; the capture documents the entry view + AutoFill state instead of a full keyboard.
- Attempts to toggle "Connect Hardware Keyboard" via AppleScript failed with "A privilege violation occurred. (-10004)" (no Accessibility permission for System Events); no TCC dialog appeared.
- This step is therefore only partially captured: keyboard subview class names could not be enumerated.

Files: hierarchy.txt, screenshot.png.
