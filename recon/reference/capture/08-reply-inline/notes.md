# 08 — reply-inline (FAILED)

- Goal: swipe right on a bubble to enter inline reply mode.
- All attempts produced NO change (no reply composer, no referenced-bubble strip, no "Reply" label).

## Attempts
1. t 250 283 f 380 283 0.4 — no change. Files hierarchy.txt / screenshot.png.
2. drag 250 283 400 283 0.3 0.5 — no change. Files hierarchy-attempt2.txt / screenshot-attempt2.png.
3. t 215 280 f 401 280 1.2 — no change. Files hierarchy-attempt3.txt / screenshot-attempt3.png.

## Observations
- Horizontal swipe over the bubble is swallowed by the transcript's scroll/gesture layer; the bubble moved by <1 pt only (204.7 → 204.2), no reply UI.
- Retried once (and once more with slower drag) per instructions; recorded as failure. Consequently step 09 is also not captured.
- Alternative action path found: long-press → 'More…' enters multi-select mode (see 10-selection/select-mode-*): message Selected, Cancel button at top, Delete/Forward toolbar; no Reply action.

Files: hierarchy.txt, screenshot.png, hierarchy-attempt2.txt, screenshot-attempt2.png, hierarchy-attempt3.txt, screenshot-attempt3.png.
