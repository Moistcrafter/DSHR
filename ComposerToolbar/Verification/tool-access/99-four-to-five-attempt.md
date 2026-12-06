# Native four-to-five attempt

- Guard preserved: setNeedsLayout only for seedsInsetHistory && appliesInsetLayoutInvalidation.
- Native before: four 'tapback probe' bubbles; latest Sticker y413.7, bottom 460.8;
  entry y489.7; visible gap 28.9 pt.
- Native after: five bubbles; new Sticker y413.3, bottom 460.4; entry 489.7;
  visible gap 29.3 pt.
- The 11.7 s recording (99-native-quad-send.mov) ends with the composer still
  containing the draft and only four bubbles. It did NOT include send onset.
- Therefore onset, curve, and flight brightness are NOT available from this recording.
- Standalone --fixture-parity-triple now seeds four messages and builds, but no
  standalone four-to-five live recording was made.
- No paired live send comparison is claimed. Animation changes remain pending.
