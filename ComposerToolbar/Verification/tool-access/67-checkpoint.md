# Checkpoint — bottom-inset settle fix verified

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 67-inset-fix.patch.
- Fix: keyboardWillChangeFrame now calls view.setNeedsLayout() after updateEntryViewHeight().
- Before: populated normal bottom inset stuck at 405; after: three repeated runs settle at 385 with latest cell y441..489.
- Native populated keyboard-open bottom is 385; demo now matches in repeated runs.
- Full suite after fix: 8/8 passed (66-full-suite-after-inset-fix.log).
- Context menu, tapback removal, send handoff evidence unchanged.
