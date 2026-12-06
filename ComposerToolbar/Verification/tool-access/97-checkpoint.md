# Checkpoint — seeded standalone inset A/B

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 97-seeded-inset-ab.patch.
- Same deterministic store: 46 messages, fixed timestamps, draft "motion probe", keyboard open, same action; 47 items after send.
- A (with view.setNeedsLayout) x2 and B (disabled via launch arg) x2 all settle at bottom=385, entry={{79,489.7},{262.7,40.3}}, last cell 441..489. 405 does NOT reproduce.
- Therefore the setNeedsLayout fix is NOT accepted as demonstrated; animation/inset changes remain pending.
- Bubble proxy bounds in 96 are not like-for-like geometry; corrected.
- Full suite 12/12: 97-full-suite-seeded-ab.log.
- Tapback renderer remains fixture-only; production does not render badges.
- Simulator serialized; uncommitted.
