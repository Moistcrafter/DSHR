# Keyboard-open transition — paired native/demo

Recorder: CoreSimulator screen recording previously stuck at "Resource busy". A simulator shutdown/boot cleared it. Software keyboard was forced with kbctl NO 0 after the reboot; without that, the first composer tap produced a Paste/AutoFill edit callout and stale Keyboard Focused state instead of the keyboard.

Native recording: 59-native-keyboard-open.mov.
- 402x874 analysis frames, 26 fps.
- Entry message field run at x=201:
  20.192 s: 805..845 (closed)
  20.231 s: 789..829
  20.269 s: 688..730
  20.308 s: 624..665
  20.346 s: 547..587
  20.385 s: 521..561
  20.423 s: 503..543
  20.462 s: 497..536
  20.500 s: 493..533
  20.538 s: 491..531
  20.577 s: 490..530
  20.615 s: 489..529 (open)
- Native AX after tap: entry {{0,489},{402,57}}, keyboard {{0,590},{402,226}}, field {{79,489.7},{262.7,40.3}}.
- Transition span from closed frame to 489: between 0.385 and 0.423 s.

Demo recording: 59-demo-keyboard-open.mov.
- 26 fps.
- Entry message field run at x=201:
  21.077 s: 805..845 (closed)
  21.115 s: 721..761
  21.154 s: 630..670
  21.192 s: 571..611
  21.231 s: 523..563
  21.269 s: 507..547
  21.308 s: 497..537
  21.346 s: 493..533
  21.385 s: 491..531
  21.423 s: 490..530
  21.462 s: 489..529 (open)
- Transition span from closed frame to 489: between 0.346 and 0.385 s.

Both move the same field from 805 to 489 and settle on the same open run (489..529). The native end is at most one 26 fps frame (0.038 s) later than the demo end. Intermediate positions differ by up to ~68 pt early and converge by ~0.19 s; that difference is within the sampling/onset uncertainty and is not being "fixed" without a higher-rate native trace. No inset code was changed.

Frame stills: 59-frames/native-20.192, native-20.231, native-20.577, native-20.615, demo-21.077, demo-21.115, demo-21.462.
