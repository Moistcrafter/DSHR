# Controlled before/after transcript and send trace

## Native baseline (one outgoing "tapback probe", keyboard open)

Source: 93-native-one-message-hierarchy.txt, captured live after send.

- messageBodyField {{79.0,489.7},{262.7,40.3}}, Keyboard Focused.
- Keyboard {{0,590},{402,226}}.
- Date/text cells above bubble: {{0,170.7},{402,26.3}} and {{0,211.7},{402,13.3}}.
- Bubble cell {{0,232.0},{402,40.3}}; Sticker {{247.3,232.0},{138.7,47.1}}.
- Delivered cell {{0,278.3},{402,13.3}}.
- Entry-to-bubble-bottom gap: 489.7 - 272.3 = 217.4 pt.

## Demo controlled parity fixture

Launch: --fixture-parity-message --inset-trace. One outgoing "tapback probe" at 7:01 AM; no date header or delivered row.

- Initial, keyboard closed: Cell {{0,62},{402,48}}; entry {{91,805.7},{238.7,40.3}}.
- Keyboard open: Cell still {{0,62},{402,48}}; entry {{79,489.7},{262.7,40.3}}; keyboard {{0,590},{402,226}}.
- Typed: same geometry; send button present.
- After send and settle: two Cells {{0,62},{402,48}} and {{0,110},{402,48}}; entry empty at {{79,489.7}}; keyboard unchanged.
- Entry-to-second-cell-bottom gap: 489.7 - 158 = 331.7 pt.

## Finding — cross-fixture diagnostic only

The 114.3 pt difference is labeled a CROSS-FIXTURE DIAGNOSTIC, not a matched parity result:
- The native baseline is one message AFTER sending, while the demo snapshot is two messages AFTER sending.
- The native measurement used the text cell bottom (272.3), while the demo used the bubble-cell bottom (158).
- Native has date/time and Delivered rows; the demo fixture has neither.
- Native is bottom-anchored; the demo fixture is top-anchored.
- Like-for-like visible bubble bounds have not been compared under the same start/end sequence, keyboard state, status rows, and send onset.

The demo send trace at flight/mid/settled is captured, but no matched native recording with the same start/end sequence and identical draft has been made yet. Send spacing/brightness parity is therefore NOT established.

## Evidence

- Demo: 93-controlled-initial/keyboard-open/typed/sent-flight/sent-mid/sent-settled .png and accessibility files.
- Test: testControlledSendParity asserts the demo's one-message before state and two-message after state.
- Native: 93-native-one-message-hierarchy.txt, 93-native-one-message.png.
- Full suite 10/10: 93-full-suite-controlled-parity.log.
