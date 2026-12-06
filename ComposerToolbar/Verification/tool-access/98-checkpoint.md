# Checkpoint — guard preserved; live send attempt incomplete

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 98-send-attempt-triple.patch.
- Guard preserved: setNeedsLayout only when seedsInsetHistory && appliesInsetLayoutInvalidation.
- Native three-message start recorded; attempted send produced NO fourth bubble, so the recording has no handoff.
- Standalone triple parity fixture added and build verified; no paired live send trace yet.
- 405 remains non-reproduced in the seeded A/B.
- Build succeeded: 98-build-triple-fixture.log.
- Simulator serialized; changes uncommitted.
