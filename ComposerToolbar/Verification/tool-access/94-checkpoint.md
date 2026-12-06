# Checkpoint — tapback renderer isolated; controlled parity measured

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 94-controlled-parity.patch (includes TapbackHeart.imageset binaries).
- Corrected tapback claim: only frames/AX image identity matched; native five-layer platter and separate aggregate cell are NOT reproduced. Renderer is fixture-only; production picker dismisses.
- Controlled parity fixture added: one outgoing "tapback probe", same draft send.
- Demo before/after measured; native one-message baseline measured. The 114.3 pt gap is a CROSS-FIXTURE DIAGNOSTIC: native one-message post-send/text-cell bottom vs demo two-message post-send/bubble-cell bottom; status rows and anchoring differ. Not a matched parity result.
- Demo send flight/mid/settled screenshots captured; matched native recording pending.
- testControlledSendParity passes; full suite 10/10 (93-full-suite-controlled-parity.log).
- Simulator serialized; changes uncommitted.
