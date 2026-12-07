# Composer Toolbar

Open `ComposerToolbar.xcodeproj` in Xcode 27.3 and run the `ComposerToolbar` scheme on the arm64 iOS 27.3 simulator. The checked-in project builds directly. Run `xcodegen generate` from this directory only when changing `project.yml`.

```sh
xcodebuild -project ComposerToolbar.xcodeproj -scheme ComposerToolbar \
  -destination 'id=64A86C9F-43BB-4879-97AD-AE2208A7DC11' \
  -parallel-testing-enabled NO test
python3 Verification/compare.py
```

The hierarchy comparison currently exits with status 1. The typed accessibility comparison still differs from the reference capture and is required for a passing result. The earlier full UIKit capture is retained for diagnostic comparison alongside the newer settled captures.

The app is a standalone composer. Send appends the draft to the local conversation history, displays it in the transcript, and clears the field after the write succeeds. The transcript reloads the saved history at launch. The plus button presents the seven rows visible in the captured menu. The project uses simulator SDK and system-framework declarations for the private UIKit material and the EmojiKit text view. It reconstructs the backdrop and the version 9 extension bitmap decoder locally. The debug capture checks that ChatKit and BubbleKit are unloaded in the empty, typed, and menu states.

## Connect the simulator to a running DSH Desktop

With DSH Desktop running and the simulator build installed, close DSH Remote in the simulator and run `bash Support/connect-desktop-simulator.sh` from this directory. The command uses the Desktop profile watcher to issue a login URL for the existing gateway, launches DSH Remote with that URL, and restores the Desktop profile. Desktop keeps its existing process and chats. The gateway is reachable from the simulator on the same Mac.

## Reference and recovery

The input was the preserved arm64 ChatKit build 1491.300.74 on iOS 27.3 (24C5049d), UUID `F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA`, SHA-256 `2940282f9293d552a6830143984a39350c4c3d68614778dc9192a3eea6d2bac6`. IDA 9.5 with Hex-Rays 9.5.0.261026 analyzed a scratch copy. The recovered pseudocode and ARM64 call targets are in [Verification](Verification). The existing reference captures are under [recon/reference/capture](../recon/reference/capture) and [recreation/evidence/runtime](../recreation/evidence/runtime).

| Surface | Reference entry points and observed path |
| --- | --- |
| Entry construction | `0x1d0b74aec` initializes the entry, attaches the button container and clip, constructs the content scroll view at `0x1d0b635d4`, then installs Send. `0x1d0b725ec` applies the default glass to the clip and plus. The UIKit calls resolve to `_GlassGroup(foreground: false)`, `UIView._background`, and `_Glass(.regular.adaptive(true), smoothness: 0).flexible(true)`. |
| Layout and window | `0x1d0b70d40` notifies the window delegate. `0x1d0b70dc0` lays out the container, computes the cover, then lays out the plus, text, and Send. `0x1d0b8194c` passes empty button-container hits through. |
| Text | `0x1d09b9cac` selects TextKit 2 in the observed branch. `0x1d0c7965c` calls the superclass initializer on `EMKTextView`. `0x1d0b69da8` configures the message body. Text changes enter through `0x1d0b667f0`, propagate through `0x1d0b78bf8`, and reach `updateEntryView` at `0x1d0b7a2b0`. |
| Plus and menu | `0x1d12723b8` builds the plain capsule configuration. `0x1d1272268` uses `plus`, 19 pt, regular, medium, with a hierarchical label color. Tap dispatch is at `0x1d0b79848`. Presentation begins at `0x1d0af7f18` and anchors the popover through `0x1d0af809c`. `0x1d0af8fe0` hides the arrow and applies flexible glass with the `messagesTapback` subvariant. `0x1d0af8ed0` configures the zoom transition. Menu load, initial snapshot, and subsequent appearance are at `0x1d0f021bc`, `0x1d0f022cc`, and `0x1d0f02444`. Dismissal is at `0x1d0af85e4`. |
| Extension icons | `0x1d0a0d9a8` resolves icon format 14 and appearance-specific options through the extension proxy. `0x1d0a0da34` decodes the cached bitmap with `LICreateIconFromCachedBitmap` and wraps its CGImage in a UIImage. |
| Send | `0x1d0e89d18` initializes the filled capsule. `0x1d0e89b40` uses the default body font’s point size, bold weight, and medium scale for `arrow.up`. `0x1d0b79e98` posts the send notification and calls `messageEntryViewSendButtonHit:`. The reference controller then prepares its composition through `0x1d091ab08`. |
| Long press | `0x1d0b79920` checks for the recognizer's began phase and calls the input delegate subject to its Photos policy. The reference proceeds through `0x1d0c24f60` to the Photos extension. The demo exposes the gesture callback but does not host the extension. |

The [lifecycle trace](Verification/lifecycle.md) follows initialization, window attachment, layout, interaction, dismissal, and teardown. It links the function index and Hex-Rays export.

## Verification scope

The reference fixture uses a 402 × 874 pt display at 3×, dark appearance, a connected hardware keyboard, and the draft `hello from reference`. Screenshots and both hierarchy formats are in [Verification](Verification). The UIKit comparison rounds coordinates to 0.001 pt to account for the capture formatter. The AX comparison uses the captured 0.1 pt precision and checks class, depth, frame, identifier, and label. The UI test checks the measured frames within one physical pixel.

[The recorded comparison](Verification/comparison.diff) covers the composer and glyph geometry, the full UIKit composer subtree, the typed AX subtree, and the menu AX subtree. All 10 core UIKit entries and all 56 menu accessibility entries matched the captured reference. The full UIKit composer subtree matched 63 of the 67 reference entries. The latest typed accessibility captures match 29 of 32 reference entries. Both apps expose the focused typing field as TextField with the iMessage placeholder. Two extra demo containers and three horizontal scroll-indicator entries differ. The captures used the same XCTest harness, draft, simulator, and visible software keyboard. The clear-plugin button, its three descendants, and the hidden divider match. The four remaining UIKit differences are scroll-indicator geometry. The local decoder matched the native output for both extension icons across 12 requested scale and appearance combinations.

The UI tests cover opening and dismissing the menu, entering and submitting a draft, and expanding and clearing a multiline draft with the plus and Send frames anchored. The software-keyboard test also checks that the field is above the keyboard immediately after focus, before typing. The stored hierarchy counts are for the earlier hardware-keyboard fixture. The latest software-keyboard captures are separate. Alternate appearances and input modes, extension actions, Photos presentation, menu reorder, message delivery, and transcript send animation remain outside the verified fixture.

A new LLDB comparison on the same simulator matched all 67 UIKit nodes in order for the settled empty composer, including depth, class, frame to 0.001 pt, and captured symbol names. The [Messages capture](Verification/settled-empty-reference.txt) and [demo capture](Verification/settled-empty-demo.txt) are included in the verification script.

The same comparison matched all 67 UIKit nodes after inserting `hello from reference` through the text view in each app and laying out the window without opening the keyboard. Both drafts were cleared after capture. The [typed Messages capture](Verification/settled-typed-reference.txt) and [typed demo capture](Verification/settled-typed-demo.txt) cover the composer with Send visible. The typed accessibility comparison still records differences.

The demo and Messages use UIKit’s keyboard guide and the same inset spring on presentation and dismissal. The settled plus and field frames match on the simulator fixture. Interactive keyboard movement and display-frame timing remain unverified. See the [frame measurements and trace](Verification/lifecycle.md#keyboard-focus-and-return).

A paired three-line LLDB capture matched all 69 UIKit nodes in order after focusing the field, inserting the same text, dismissing the keyboard, and allowing layout to settle in both apps. This includes the text selection and cursor descendants, scroll indicators, and placeholder order. Both drafts were cleared after capture. The comparison covers this focus history. See the [multiline comparison](Verification/comparison.diff).

Launch the installed demo with `xcrun simctl launch --terminate-running-process booted local.recovery.ComposerToolbar --incoming-bubble-fixture` to see the fixed-size incoming reference bubble. The crop matched the native probe pixel for pixel at 3× in dark appearance. The left-tail outline now adapts to width at the fixture height. The native and demo paths matched at 100, 150, and 200 pt. Other heights and arbitrary message sizing remain open. See the [runtime comparison](Verification/lifecycle.md#transcript-drag).

The [local conversation store](Sources/LocalConversation.swift) records a stable UUID, sender, text, and send time for each message. It preserves append order and writes atomically in the app’s Application Support directory. Both sender roles use the same append interface. The composer is wired to the local sender. Saved text is displayed in individual bubbles. Consecutive plain messages from the same sender within 60 seconds share a trailing tail. The earlier bubble retracts its tail over 0.3 s when another message joins its group. Network delivery, a peer UI, and timestamp display are still open.

Use `--outgoing-bubble-fixture` to display the settled outgoing reference bubble. It uses the reflected outline and the captured blue gradient sampled in transcript coordinates. On the dark 3× fixture, 67,485 of 69,355 crop pixels match the native reference. The remaining raster differences are open. Live Send uses the recovered right-anchored position springs and width animation. See the [native and demo send traces](Verification/lifecycle.md#live-send-and-tails) for timing and remaining differences.
