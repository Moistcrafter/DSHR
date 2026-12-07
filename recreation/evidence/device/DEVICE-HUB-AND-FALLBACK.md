# Device Hub access and simulator fallback

## Result

DeepSeek Harness's Device Hub workflow is **not exposed in this Codex session**. The current tool registry has no `DeviceInteractionStartSession`, `DeviceInteractionStartWorkspaceSession`, `DeviceInteractionInstallAndRun`, `DeviceEventSynthesize`, or `DeviceInteractionEndSession`. The local `device-interaction` skill at `/Users/<user>/.agents/skills/device-interaction/SKILL.md` documents these calls and the required session lifecycle, but a skill alone does not provide the tools. The local Codex MCP configuration also has no Device Hub server entry. Therefore Device Hub itself could not be set up or verified here.

## Working simulator path demonstrated

XcodeBuildMCP is available and can provide screenshots plus a semantic accessibility snapshot with ref-based taps and scroll swipes. On 2026-12-04, this session:

- Found the booted `AI AGENTS ONLY USE THIS` simulator, iOS 27.3, UDID `062704A2-4077-460B-89AC-EA3EA22B094D`.
- Captured a 368×800 screenshot and a semantic UI snapshot (238 elements, 13 tap targets, 1 scroll region).
- Swiped up on the snapshot's scroll ref `e6`; the action succeeded and a fresh snapshot was returned.
- Tapped the snapshot's `ChatKit Probe` target `e95`; the action succeeded. A subsequent snapshot exposed the conversation UI (`Message` field, `Back`, conversation title, and `add` button; 132 elements). The screenshot is [xcodebuildmcp-after-tap.jpg](xcodebuildmcp-after-tap.jpg).
- Performed a second ref-based swipe on the conversation scroll ref `e32`; the gesture call succeeded, though the reported start/end coordinates were near the bottom edge, so this does not establish meaningful content movement.

This proves simulator screenshots, semantic hierarchy snapshots, and tool-mediated taps/scroll gestures work through XcodeBuildMCP. It does **not** prove Device Hub is available to DeepSeek Harness, that the app target launches, or that a gesture changed app state. Snapshots expose useful element refs and summary targets; they are not the full coordinate/hitPoint hierarchy described by Device Hub.

## Current project blocker

`MessagesRecreation` failed to build and launch on the selected simulator. The linker reported undefined `_main` and a missing auto-linked `UIUtilities` framework. The screenshot and gesture demonstration used the already-booted simulator's existing UI. Fixing the app target is separate from connecting Device Hub.

## Setup required for DeepSeek Harness

1. Make the Device Hub MCP server/tool provider available to the DeepSeek Harness session. Its tool list must include the five `DeviceInteraction*`/`DeviceEventSynthesize` calls above; copying the skill file alone is insufficient.
2. Load the local `device-interaction` skill into that harness and grant it a workspace-backed Device Hub session for this checkout.
3. Start `DeviceInteractionStartWorkspaceSession`, install/run the selected app with `DeviceInteractionInstallAndRun`, capture screenshot plus hierarchy with `DeviceEventSynthesize`, then use hierarchy hit points for touches and recapture after each action. End the session with `DeviceInteractionEndSession`.
4. Confirm the tool calls return actual hierarchy/screenshot data and an observed UI transition in that harness. Do not count the XcodeBuildMCP demonstration above as Device Hub verification.

The provider endpoint/configuration for DeepSeek Harness is not present in this workspace or the active Codex tool registry, so this checkout cannot supply the missing provider configuration by itself.
