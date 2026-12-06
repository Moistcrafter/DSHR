# Send handoff evidence — native video vs demo static

Native source: recreation/evidence/device-recreation/84-send-animation/send-recording.mp4.
- 1206x2622, 26 fps, 253 frames, 13.683 s.
- Blue-bubble motion detected in 109 frames from t=5.538 s to t=8.000 s.

Native flight measurements (points):
- Start (t 5.538): x=73.0, y=490.0, w=308.3, h=9.3 (clipped entry bubble; full bubble appears by 5.692: y466, h33.3).
- Midflight (t 6.0): y=340, h=159.3.
- Near-land (t 6.5): y=226, h=273.3.
- Final (t 7.192): x=231.0, y=232.0, w=154.3, h=46.3.
- Final bubble bottom = 278.3; entry top = 489; final bottom spacing = 210.7 pt.
- Average blue interior brightness:
  - start y490: (20.6, 88.1, 147.0);
  - y443: (23.0, 114.6, 194.9);
  - y340: (37.8, 148.8, 251.8);
  - final y232: (49.5, 151.8, 252.1).

Demo one-message fixture final (context-fixture.png):
- bubble frame y=228.667, h=48, bottom=276.667; entry top=489; final bottom spacing=212.3 pt (1.6 pt from native).
- average blue interior: (51.2, 153.8, 254.9), up to 2.8 units per channel from native (49.5,151.8,252.1).

The static fixture differs from the native final frame by about 1.6 pt and up to 2.8 RGB units per channel. A static fixture cannot verify the demo’s actual send landing or brightness at handoff. The in-flight brightness curve and exact landing time are not yet paired with a demo recording. The stale recorder was later cleared by a simulator reboot, but the first demo send recording ended before the send handoff, so that pairing still needs a retry.

Native throw layer evidence already in repo: position spring 0.879791 s, width CABasicAnimation 0.4 s at speed 2, timing (0.541951,0;0.58,1). Demo animateSend uses the same spring 141.75909/17.35028 and width timing.

Evidence: send-recording.mp4, 137-delivered.png, 120-input-pressed.png, context-fixture.png, /tmp/native-send-frames (temporary extracted frames).
