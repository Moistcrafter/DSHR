# Live send recording attempt — native side failed to produce handoff

- Guard preserved: keyboardWillChangeFrame calls setNeedsLayout only when
  seedsInsetHistory && appliesInsetLayoutInvalidation.
- Native start: three 'tapback probe' bubbles, keyboard open.
- Recording: 98-native-triple-attempt.mov, 29.79 s.
- After the attempted type/send sequence the composer is empty but the transcript
  still shows THREE bubbles; no fourth bubble was created. See 98-native-triple-end.png.
- Therefore this recording does not contain a send handoff and cannot be used to
  measure initial tail visibility, onset, curve, brightness, or spacing.

The standalone --fixture-parity-triple branch was added and builds, but the demo
standalone recording has not yet been made. No paired live send comparison is claimed.

A/B remains: 405 did not reproduce; setNeedsLayout is retained only for the
seeded A/B fixture.
