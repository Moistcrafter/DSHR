# Bottom-inset settle fix — 405 -> 385

## Symptom

A populated normal transcript after keyboard frame changes could keep bottom inset 405 while the entry view had already raised to 489. Trace 23 includes settled rows:
- 16864.9033: top=62, bottom=405, items=46, last=(0,441,402,48).
That places the last bubble bottom at 489 against an entry top inferred from 874-405=469, a 20 pt discrepancy between the recorded cell bottom and the entry position inferred from the inset. A simultaneous entry-frame sample is needed to measure actual overlap.

## Proposed cause

keyboardWillChangeFrame only called updateEntryViewHeight(). If the keyboard guide settled after the last root layout pass, viewDidLayoutSubviews did not run again, so transcript.updateInsets kept the previous bottom value from a transient entry frame.

## Fix

In keyboardWillChangeFrame, after updateEntryViewHeight(), call view.setNeedsLayout() so the next root layout recomputes:
bottom = view.bounds.maxY - entryView.frame.minY.

File: ComposerToolbar/Sources/Composer.swift.

## Verification

- After fix, three normal testInsetMotionWindow runs all end at top=62, bottom=385, latest cell (0,441,402,48):
  - 65-normal-inset-after-fix.txt
  - 65-normal-inset-repeat-1.txt
  - 65-normal-inset-repeat-2.txt
- Before fix, trace 23 ended at bottom=405 with 46 messages. The three post-fix runs ended with 60, 61, and 62 messages. A controlled before/after with identical state is still needed to isolate the layout invalidation.
- Full UI suite after fix: 8/8 passed, TEST SUCCEEDED (66-full-suite-after-inset-fix.log).
- Native populated keyboard-open bottom inset is 385; the post-fix demo now matches it in repeated runs.
- No other inset constants or animation code changed.
