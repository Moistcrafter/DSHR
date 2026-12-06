# Seeded standalone inset A/B

Same binary, same deterministic seeded store, same timestamps, draft, keyboard, and action sequence.

## Seeded state

- 46 local messages from a fixed text cycle; sentAt = 1700000000 + index * 60 (deterministic).
- Draft typed: "motion probe".
- Action: tap composer, wait 10 s, type, send, wait 6 s.
- Final messages: 47 in every run.
- Toggle: --disable-inset-layout-invalidation skips view.setNeedsLayout() in keyboardWillChangeFrame.

## Simultaneous settled samples

Inset is the final transcript bottom from inset-trace.txt; entry frame is from the settled accessibility tree.

| run | invalidated | final bottom inset | entry frame | last cell | 405? |
|-----|-------------|--------------------|-------------|-----------|------|
| A1 | yes | 385 | {{79.0,489.7},{262.7,40.3}} | 0,441,402,48 | no |
| A2 | yes | 385 | {{79.0,489.7},{262.7,40.3}} | 0,441,402,48 | no |
| B1 | no | 385 | {{79.0,489.7},{262.7,40.3}} | 0,441,402,48 | no |
| B2 | no | 385 | {{79.0,489.7},{262.7,40.3}} | 0,441,402,48 | no |

Items, latest index, content offset, and last cell are identical across all four runs (47 items, latest 46, offset 2028.6667, last cell 441..489). Entry top 489.7 vs last-cell bottom 489.0 leaves a 0.7 pt subpixel gap.

## Result

405 does NOT reproduce in either the with-invalidation or without-invalidation branch, in two repeats each. Under this seeded standalone setup the layout invalidation has no measurable effect on the settled bottom inset or entry frame.

The earlier 405 observation is therefore not reproduced by this controlled A/B, and the setNeedsLayout fix is NOT accepted as demonstrated. The animation/inset changes remain pending.

## Evidence

- 97-inset-A1/A2/B1/B2.log
- 97-inset-A1/A2/B1/B2-trace.txt
- 97-seeded-A1/A2/B1/B2-settled.png and .txt
