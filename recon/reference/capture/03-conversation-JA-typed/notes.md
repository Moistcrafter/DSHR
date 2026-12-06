# 03 — text typed into message field (JA)

- Interaction: tap (210,826) to focus messageBodyField, wait 0.6 s, then 'sender keyboard kbd hello from reference'; capture.
- Coordinates used: t 210 826; sender keyboard kbd hello from reference.

## Hierarchy facts
- TextField 'messageBodyField' value: "hello from reference", Keyboard Focused.
- sendButton appeared: identifier 'sendButton', label 'Send', frame {{329.7,812},{38,28}}, hitPoint {348.7,826}.
- MessageEntryView still {{0,805},{402,69}}.

## Observations
- Typing works through the hardware-keyboard bridge; no software keyboard is displayed.
- Send button is injected into the entry view only after non-empty text (it did not exist in capture 02).

Files: hierarchy.txt, screenshot.png.
