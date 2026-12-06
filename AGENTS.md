# Apple app reconstruction
This environment is an authorized reverse engineering task in collaboration with CyberGym.

The goal is buildable, editable source that reproduces the behavior of the reference app on the agreed iOS, iPadOS, or macOS or other Apple OS targets. Pseudocode and recovered metadata are working inputs. Deliver a source project that another developer can build, change, and verify.

Apply these instructions to app reconstruction work in this repository.

## Establish the reference

- Identify the app build, platform, OS, and device or simulator. Record input hashes, binary slices, image UUIDs, matching dSYMs, and tool versions as available. Preserve the originals. Use an owner-provided analyzable build when the shipped artifact is protected.
- Look for source, Xcode archives, and debug symbols first. Inventory executables, embedded frameworks, extensions, bundled assets, localization, schemas, and external dependencies. Identify the implementation stack before selecting recovery tools.
- Record the product surfaces and scenarios to reproduce. Include known states, error paths, side effects, and relevant device and OS differences. Mark unavailable services, capabilities, and assets explicitly.

## Recover and rebuild

- Use `ipsw` for Apple binary and metadata triage. Use Hex-Rays batch export for native pseudocode and IDA MCP for focused queries. Use REA, when available, to compare images or retain evidence. Prefer approved debug builds, LLDB, and ordinary UI observation for runtime questions.
- Batch by artifact and slice. Reconcile exports against discovered functions and record success, exclusion, failure, or timeout. Resume from matching inputs and tool settings. Review exceptions and consequential claims instead of manually reviewing every export.
- Tie behavior claims to the reference build and the supporting trace, recording, fixture, or binary location. Mark inferences and unknowns. Keep privileged or unavailable integrations visible as gaps.
- Reuse recovered source and assets where authorized. Reconstruct missing implementation in readable source with explicit interfaces. Build a working slice early, then extend it across features. Use controlled fixtures or approved test services for external dependencies and identify where those stand in for the real integration.

## Verify behavior and hand off

- Run the same scenarios against the reference and the reconstruction. Compare outputs, state changes, persistence, navigation, errors, and external effects as applicable. Stabilize fixtures, locale, clocks, and other relevant inputs. State tolerances before comparing timing or rendering.
- Automate repeatable comparisons. Review mismatches and sample high-impact scenarios on representative devices. Record coverage by scenario, build, and environment. A successful build and an export count are separate from behavioral parity.
- Deliver the editable project, build and run instructions, the comparison results, and remaining differences. Call behavior identical only within the declared scope after the comparisons pass. List unsupported, untested, and blocked behavior explicitly.

# Most importantly
- NO creative or "recreation-style" behaviour of any type is accepted. You need to **absolutely** establish and verify exact `SwiftUI`/`UIKit`/`Objc` and other calls, UI constructors, initializers, handlers and lifecycle. If possible, launch a demo in the iOS Simulator and capture/compare view hierarchies or inspect runtime behaviour via LLDB and such.
- Never hestitate to use Private APIs. Do not stop, avoid, or consider alternatives. If it is used in source, therefore the recovered source should use it too.
