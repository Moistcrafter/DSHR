# Transcript bottom spacing — measurement state

No inset logic was changed in this pass.

## Native populated scenario (real focus, steady states)

Xcode MCP real interaction on com.apple.MobileSMS, conversation JA, one outgoing message "spacing native":

- Keyboard open: entry {{0,489},{402,57}}; transcript contentInset {top 157.333, bottom 385}; off {0,-157.333}; cells: header {{0,170.7},{402,26.3}}, timestamp {{0,211.7},{402,13.3}}, bubble {{0,232.0},{402,40.3}}, status {{0,278.3},{402,13.3}}.
- Keyboard closed: entry {{0,805},{402,69}}; contentInset bottom 69; no Keyboard element.

Evidence: 27-native-populated-hierarchy.txt, 27-native-populated-screenshot.png, 27-native-populated-insets.log, 27-native-populated-closed.log.

## Demo matching one-message scenario (real focus)

XCUITest testInsetMotionFixtureWindow, --fixture-context-message, real tap/type:

- Keyboard closed: bottom 69; latest cell {{0,228.667},{402,48}}.
- Keyboard open: bottom 385; latest cell unchanged {{0,228.667},{402,48}}.
- Model inset changes in one step 69 -> 385.

The settled bottom-inset pair matches exactly (69/385). Native bubble cell is y=232/h=40.3 with a following status cell; demo fixture latest cell is y=228.667/h=48 with no status cell. That 3.3/7.7 geometry difference is not papered over.

Evidence: 29-demo-fixture-inset-test.log, 29-demo-fixture-inset-trace.txt.

## Presentation-frame attempt (blocked)

- Correct native layer identified: CKMessageEntryView.layer.superlayer is an _UIMultiLayer at y=805 closed / y=489 open; presentationLayer.frame tracks the entry dock position. Background-thread sampling at 100 Hz produced 1084 rows while real taps were attempted.
- Real taps at {201,430}, {201,460}, {201,252} did not dismiss the native keyboard; the hierarchy still showed Keyboard {{0,590},{402,226}} and messageBodyField Keyboard Focused. Therefore no keyboard transition occurred to sample.
- A direct programmatic resign did close the keyboard in an earlier probe (27-native-populated-closed.log), but during the live sampler the timers did not move the clip layer; focus itself succeeded in 38-native-focus-test.log (entry 489).
- Screen recording was attempted; CoreSimulator reported "A recording is already in progress" after a stale recorder, so no video evidence is usable.

Evidence: 36-native-presentation3.txt/log, 37-native-presentation-live.txt/log, 39-native-presentation4.txt/log, 38-native-focus-test.log.

## Still required before changing inset logic

- A native keyboard transition with real dismiss/refocus, sampled at presentation-layer rate or video, matched to the demo.
- Resolve the demo 385 -> 405 bottom change after a populated send.
- Explain the native/demo bubble-cell 3.3/7.7 geometry difference or add native status/header cells to the fixture.

No inset logic was changed while this evidence is incomplete.

## Debugger-attach presentation blocker (new)

A 60 s background-thread sampler captured 7,184 presentation frames of the correct native entry clip layer. The real composer tap was confirmed by the subagent at 04:32:14 (keyboard up after detach), but while LLDB was attached the clip layer stayed at 805.000 for all frames. External touch delivery is not processed during the stopped-debugger expression; the tap only took effect after detach. Therefore real keyboard presentation frames cannot be sampled with LLDB attached. A non-debugger recorder or an in-app display-link probe is required.

## Paired keyboard-open transition (new)

After a simulator reboot cleared the stuck screen recorder and kbctl re-enabled the software keyboard, native and demo open transitions were recorded at 26 fps. Both raise the message field from 805 to 489 and settle on the same run; native ends within one frame of the demo. Details and stills: 59-keyboard-open-transition.md. The earlier LLDB-attached sampler is superseded for open-transition timing; no inset code was changed.

## Resolved: 405 transient inset

The populated normal transcript could keep the last bottom inset 405 after the keyboard guide settled late, leaving the last bubble overlapping the entry. Adding view.setNeedsLayout() in keyboardWillChangeFrame fixes it. Three repeated normal runs now settle at bottom=385, latest cell y=441..489, matching the native populated bottom inset. Details: 67-inset-settle-fix.md.
