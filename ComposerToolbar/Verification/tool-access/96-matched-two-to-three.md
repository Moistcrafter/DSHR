# Matched two-to-three send comparison

Both runs now have the same start/end sequence:
- start: two outgoing "tapback probe" messages;
- draft: "tapback probe";
- keyboard open;
- end: three outgoing "tapback probe" messages.

## Explicit fixture gap

Native has visible date/time rows and Delivered rows. The demo parity fixture has no date/time or Delivered/status rows.

## Proxy bounds — NOT like-for-like geometry

Native uses the visible Sticker bubble child; the demo exposes only a full-width bubble cell (48.0 vs native Sticker 47.1, a 0.9 pt fixture gap). These are proxy bounds, not like-for-like bubble geometry, and are not used to claim parity.

Native before:
- older Sticker {{247.3,232.0},{138.7,47.1}}, bottom 279.1;
- latest Sticker {{247.3,306.3},{138.7,47.1}}, bottom 353.4;
- entry 489.7; gap to latest visible bubble = 136.3 pt.

Native after:
- new Sticker {{247.3,356.7},{138.7,47.1}}, bottom 403.8;
- entry 489.7; gap = 85.9 pt;
- new Delivered StaticText begins at 403.0.

Demo before:
- latest bubble cell {{0,110},{402,48}}, bottom 158;
- entry 489.7; gap = 331.7 pt.

Demo after:
- third bubble cell {{0,158},{402,48}}, bottom 206;
- entry 489.7; gap = 283.7 pt.

## Diagnostic

The before gap differs by 195.4 pt and the after gap by 197.8 pt. These are cross-fixture diagnostics, not parity deltas: native includes status/date rows and is bottom-anchored; the demo fixture lacks those rows and is top-anchored.

## Send onset and brightness

The demo captures were taken at send tap, +0.35 s, and +1.35 s; the screen recording was not retained in the final result bundle. The native recording ended before the send (its last frame still shows two bubbles), so no frame-aligned native flight/brightness trace exists. Send spacing/brightness parity is NOT established.

## Evidence

- Native: 96-native-two-before-hierarchy.txt/.png, 96-native-three-after-hierarchy.txt/.png, 96-native-three-end.png.
- Demo: 96-demo-second-flight.png, 96-demo-second-mid.png, 96-demo-third-settled.png, 96-demo-third-settled-accessibility.txt.
- Test: testControlledSendParity passes both one-to-two and two-to-three stages.
- Full suite 10/10: 96-full-suite-pair.log.
