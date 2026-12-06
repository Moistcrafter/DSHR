# Checkpoint — paired keyboard-open transition

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 51-context-clean.patch (no source changes this round).
- Full suite 8/8 passed before the transition capture.
- Native and demo open transitions recorded at 26 fps: both field runs 805 -> 489; native end within one frame of demo.
- Native still open: entry 489/57, keyboard 590/226, field 489.7/40.3.
- Recorder resource-busy cleared by simulator reboot; software keyboard forced on.
- Tapbacks remain removed; send final spacing/brightness evidence retained.
