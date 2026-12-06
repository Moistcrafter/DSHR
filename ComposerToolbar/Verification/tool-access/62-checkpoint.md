# Checkpoint — paired keyboard-open transition + regression

- HEAD 3f5ac963bf5beb5455336995b264521d3f250d11; no commit.
- Patch: 51-context-clean.patch; no source changes.
- Full suite 8/8 passed after tapback removal (52-full-suite-after-removal.log).
- Demo isolation: 538 images, no ChatKit/BubbleKit, probe classes nil (53-unloaded-after-removal.log).
- Simulator reboot cleared the stuck recorder; kbctl NO 0 restored the software keyboard.
- Native and demo open transitions recorded at 26 fps; both raise entry/message field 805->489, native end within one frame of demo (59-keyboard-open-transition.md, 59-native-keyboard-open.mov, 59-demo-keyboard-open.mov).
- Send final spacing/brightness match retained (55-send-handoff-evidence.md); in-flight demo pairing still pending.
