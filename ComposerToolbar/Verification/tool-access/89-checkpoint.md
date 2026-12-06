# Checkpoint — tapback fixture renderer isolated

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch candidate: 89-tapback-exact.patch (plus follow-up isolation edits; regenerate patch).
- Fresh native applied AX tree preserved: 87-native-applied-tapback-hierarchy.txt.
- 87 log contains CALayer frames and null contents only; it does not prove mask paths, corner radii, or blending.
- Native uses a separate CKAggregateAcknowledgmentTranscriptCell and a five-layer CKTapbackPlatterView.
- Demo still renders a joined-oval badge in the normal bubble cell; NOT a pixel/mask-exact reconstruction.
- Production messages no longer render tapback badges; applyReaction is fixture-only. The production picker dismisses without applying.
- Fixture test still verifies frames, Sticker, heart_081 image identity/frame, and label.
- Full AX tree parity is not claimed.
- Simulator serialized; changes uncommitted.
