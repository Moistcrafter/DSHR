# MCP verification — Xcode + IDA (refresh)

Date: 2026-12-06. Designated simulator: Recreation Verify, UUID 64A86C9F-43BB-4879-97AD-AE2208A7DC11, iOS 27.3 (24C5049d).

## Xcode MCP — PASS

`mcp__xcode__XcodeOpenWorkspace` on `/Users/<user>/Documents/ChatGPT/sloplang/ComposerToolbar/ComposerToolbar.xcodeproj` returned:

- workspaceIdentifier: `workspace-OQCMKbYFXy`
- workspacePath: `/Users/<user>/Documents/ChatGPT/sloplang/ComposerToolbar/ComposerToolbar.xcodeproj`
- activeScheme: `ComposerToolbar`
- activeRunDestination: `Recreation Verify`

`mcp__xcode__XcodeListWorkspaces` returned:
`* workspaceIdentifier: workspace-OQCMKbYFXy, workspacePath: /Users/<user>/Documents/ChatGPT/sloplang/ComposerToolbar/ComposerToolbar.xcodeproj`

`mcp__xcode__XcodeListSchemes` returned one shared scheme, active `ComposerToolbar` (container `ComposerToolbar project`), zero truncation.

`mcp__xcode__DeviceInteractionStartWorkspaceSession` with workspace `workspace-OQCMKbYFXy`, device `64A86C9F-43BB-4879-97AD-AE2208A7DC11`, sessionIdentifier `Plus Balloon Native Open` returned deviceUUID `64A86C9F-43BB-4879-97AD-AE2208A7DC11` and interactionSessionKey `Plus Balloon Native Open`.

## IDA MCP — PASS

Scratch database copy: `/tmp/sloplang-composer/ChatKit-mcp-scratch.i64`, byte-identical SHA-256 `ae85f5e08f43ef57a28a38c541fbb2745115ab9609b8588401ecc8a38c347a85` to `/tmp/sloplang-composer/ChatKit.i64`.

`mcp__ida__open_database`:
- instance_id `b6013908919f`
- backend `idat`
- status `current`
- log_path `/Users/<user>/.idapro/mcp/sessions/f859b70c9d85.jsonl`

`mcp__ida__execute_python` on `0x1d0b79e98`:
- `FUNC_START 0x1d0b79e98`
- `FUNC_NAME -[CKMessageEntryView touchUpInsideSendButton:]`
- Hex-Rays output started `void __fastcall -[CKMessageEntryView touchUpInsideSendButton:](...)` with the same body observed by the idat batch route (notification post, `collapseTextFieldsIfInPencilMode`, delegate `messageEntryViewSendButtonHit:`, audio/dictation disable, 0.6 s debounce fallback).

`mcp__ida__close_database`:
- closed `true`
- final_lease `true`
- idb_path `/private/tmp/sloplang-composer/ChatKit-mcp-scratch.i64`

`mcp__ida__list_databases` after close: `{"instances":[]}`.

## Blockers / availability notes

- Xcode MCP was previously blocked by its own approval gate; after the client-side approval it returned the workspace/scheme/run-destination above. Device interaction was started and is being driven through the required device-interaction subagent.
- IDA MCP is now exposed to this session and works. The earlier batch `idat` route remains valid and produced the same selector pseudocode.
- The simulator has no Simulator.app in the Xcode 27.3 beta install; DeviceHub is the UI. Headless software keyboard was forced off via the private `-[SimDevice setHardwareKeyboardEnabled:keyboardType:error:]` API in a throwaway host tool (`/tmp/sloplang-composer/kbctl/kbctl`, command `kbctl <UDID> NO 0`), after which XCTest found a real software keyboard at `{{0,590},{402,226}}` and `testComposer` passed. This is a host-side simulator setting, not an app edit.
