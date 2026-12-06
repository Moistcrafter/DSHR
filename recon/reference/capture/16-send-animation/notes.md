# 16 — send animation (before/after frames)

- Goal: capture the send animation; simulator screen recording unavailable through the interaction tool, so rapid repeated screenshots were taken around the send tap.
- Interaction sequence (single session, KB conversation, Photos drawer left open):
  anim-0-pre: t 201 450 w 0.8 (dismiss nothing significant) ; t 210 503 w 0.5 ; sender keyboard kbd animation test
  anim-1-send: t 349 503 w 0.05
  anim-2: w 0.25
  anim-3: w 1.2

## Frames
- anim-0-pre: empty entry field state before typing (captured pre-typing; typing is committed at the end of the command string).
- anim-1-send: outgoing bubble 'animation test' already present above the drawer, no 'Delivered' label yet.
- anim-2: sent bubble present; capture ~0.8 s later, status area not yet Delivered.
- anim-3: 'Delivered' label visible under the bubble (~3.2 s after send).

## Observations
- The bubble insertion is effectively instant between 0.8–2.3 s tool captures; the delivered status transition was observed between anim-2 and anim-3.
- No screen-recording file could be produced (no exposed simctl/ffmpeg path in this session); the rapid screenshots are the substitute.
- The Photos drawer remained open throughout and did not block sending.

Files: anim-0-pre-*, anim-1-send-*, anim-2-*, anim-3-* (hierarchy.txt + screenshot.png each).
