# Capability smoke proof — sloplang iOS 27.3

Date: 2026-12-06 (America/Vancouver)
Simulator (sole designated): `Recreation Verify` — `64A86C9F-43BB-4879-97AD-AE2208A7DC11`, iOS 27.3 (24C5049d), iPhone17,1, booted.
Xcode: 27.3, Build 27C5035i, `/Applications/Xcode-27.3.0-Beta.2.app`. SDK: iPhoneSimulator27.3.
Session file policy: danger-full-access; approval prompts disabled.
Git: HEAD `ca41f5cce01b4efe4d97468b5cc716a49533c33a` before any feature edit.

## Result summary

| # | Check | Status | Exact command/tool | Exit | Fresh evidence |
| --- | --- | --- | --- | --- | --- |
| 1 | Xcode build ComposerToolbar | **PASS** | `xcodebuild -project ComposerToolbar/ComposerToolbar.xcodeproj -scheme ComposerToolbar -destination 'id=64A86C9F-43BB-4879-97AD-AE2208A7DC11' -derivedDataPath /tmp/sloplang-composer/CapabilityBuild -parallel-testing-enabled NO build` | 0 | `ComposerToolbar/Verification/tool-access/01-xcode-build.log`, `01-build-exit.txt` |
| 2 | Install + launch on designated simulator | **PASS** | `xcrun simctl install 64A86C9F-... /tmp/.../ComposerToolbar.app`, `xcrun simctl launch ... local.recovery.ComposerToolbar --capture-composer` | install 0, launch 0 | `02-install-launch.log`; bundle `local.recovery.ComposerToolbar`, PID `26575`, live yes |
| 3 | Real tap + keyboard typing with asserted UI changes | **PASS** | `script -q /dev/null xcodebuild test ... -only-testing:ComposerToolbarUITests/ComposerToolbarTests/testComposerFitsMultilineDraft` (XCTest physical tap + typeText) | 0 (TEST SUCCEEDED) | `04-xcuitest-typing-smoke.log`; taps field, types `first line`/newlines, asserts Send appears and value equals `first line\nsecond line\nthird line`, then taps Send |
| 4 | Fresh AX hierarchy from that interaction | **PASS** | `xcrun xcresulttool export attachments` on `/tmp/sloplang-composer/SmokeTyping.xcresult` | 0 | `04-ax-typed-multiline.txt` (TextField `messageBodyField`, value `first line\nsecond...`, keyboard `{{0,918},{402,226}}`, Send frame `{{329.7,812},{38,28}}`) |
| 5a | LLDB live attach + UIKit observation, demo | **PASS** | `lldb --batch -p <demo-pid> -s /tmp/sloplang-composer/demo.lldb` | 0 | `05-lldb-demo.log`; `UIWindow 402x874`, `ComposerRootController`, `CKMessageEntryView frame (0 805; 402 69)`; `Process 26079 detached` |
| 5b | LLDB live attach + UIKit observation, native TraceProbe | **PASS** | `./recreation/lldb/build-trace-probe.sh`; `xcrun simctl launch ... local.sloplang.TraceProbe -traceDelay 1 -seedProbeMessage`; `lldb --batch -p 25970 ...` | 0 | `05-lldb-traceprobe.log`; `CKChatController`, `CKMessageEntryView`, `CKTranscriptCollectionView`, `CKMessageEntryClipView`; `Process 25970 detached` |
| 6 | IDA Hex-Rays fresh pseudocode for known selector, scratch DB | **PASS (CLI fallback)** | `cp ChatKit.i64 ChatKit-scratch.i64` (SHA-256 equal), `/Applications/IDA Professional 9.5.app/Contents/MacOS/idat -A -S.../ida-decompile.py -L... ChatKit-scratch.i64` | 0 | `06-ida-selected-pseudocode.txt`, `06-ida-hexrays.log`, `06-ida-db-sha256.txt`; selector `-[CKMessageEntryView touchUpInsideSendButton:]` at `0x1d0b79e98` |
| 6b | IDA MCP exposed? | **NOT EXPOSED (separate)** | session MCP server list contains only `xcode`; `ida-mcp` GUI plugin 20261028.0.3 and `ida-nexus` 0.14.2 are installed but no `ida` MCP server is configured/exported | n/a | idat CLI is the working route |
| 7 | ipsw queries local simulator cache | **PASS** | `ipsw dyld info --dylibs <runtimeRoot>/System/Library/Caches/com.apple.dyld/dyld_sim_shared_cache_arm64` | 0 | `07-ipsw-query.log`; cache SHA-256 `f1292a7a88eb10e3eef4c779940cf37fe3682a38c12f71b186d94434ca200bcc`; ChatKit `1491.300.74.0.0`, BubbleKit `1491.300.74.0.0`, UIKitCore `9127.2.11.0.101` |
| 8 | Git + file read/write within sloplang | **PASS** | `git rev-parse HEAD`; `printf ... > 08-rw-probe.txt`; shell read-back | 0 | HEAD `ca41f5cc...`; 137 porcelain entries (pre-existing); probe SHA-256 `2dc660c2...`; read-back equals `sloplang-rw-probe` |

## Refresh — MCP and software-keyboard recheck (2026-12-06 02:35)

- **Xcode MCP native connector — PASS.** `XcodeOpenWorkspace` returned workspace-OQCMKbYFXy, active scheme ComposerToolbar, active run destination Recreation Verify. `XcodeListWorkspaces` and `XcodeListSchemes` confirmed the same. `DeviceInteractionStartWorkspaceSession` succeeded; a device-interaction subagent then launched com.apple.MobileSMS, tapped a conversation, focused the composer, and tapped plus without a crash. Exact output: `09-mcp-proof.md`.
- **XCTest CLI — PASS.** After forcing the software keyboard (host-side private `SimDevice setHardwareKeyboardEnabled:NO`), XCTest found the real keyboard at `{{0,590},{402,226}}`, typed, and `testComposer` passed (exit 0, TEST SUCCEEDED, `03-xcuitest-smoke-software-kb.log`, `12-plus-menu-tests.log`). The earlier `testComposer` failure was caused by the simulator keeping a hardware keyboard connected, not by a demo geometry defect.
- **IDA MCP — PASS.** `open_database` on the byte-identical scratch DB, `execute_python` Hex-Rays at 0x1d0b79e98, `close_database` final lease; see `09-mcp-proof.md`.
- **LLDB, ipsw, git, file tools** — available and successful (above).

## Plus balloon (feature work completed after the smoke)

The keyboard-open send-menu popover was wrong before the fix: top y=89.333 vs native {{28,281},{320,456.6}}. Native ChatKit sets `_setIgnoresKeyboardNotifications:YES` (CKChatSceneDelegate 0x1d08989ec / CKMessagesController 0x1d0d47648 both return 1). The demo now does the same; open/closed frames match native and three repeatable tests pass. See `13-plus-balloon-verification.md`.

## Exact evidence paths

- Build: `ComposerToolbar/Verification/tool-access/01-xcode-build.log`
- Install/launch: `ComposerToolbar/Verification/tool-access/02-install-launch.log`
- XCTest failed composite / passed typing: `03-xcuitest-smoke.log`, `04-xcuitest-typing-smoke.log`
- Fresh AX: `04-ax-typed-multiline.txt`
- LLDB demo/native: `05-lldb-demo.log`, `05-lldb-traceprobe.log`
- IDA: `06-ida-selected-pseudocode.txt`, `06-ida-hexrays.log`, `06-ida-db-sha256.txt`, `ida-decompile.py`
- ipsw: `07-ipsw-query.log`
- Git/file: `08-rw-probe.txt`
