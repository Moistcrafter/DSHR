# ChatGPT streaming text reference

The owner-provided iOS build is ChatGPT 1.2026.328 (`com.openai.chat`). Its `ChatGPT.framework/ChatGPT` SHA-256 is `4e8d5010c8426aef0d0da406eecb5c7b248f1e396ccfde736bc35e91d3a55d4a`.

`ipsw swift-dump --type TextFadeAnimator` identifies `OAIMarkdownUI.TextFadeAnimator`, with an `NSTextLayoutManager`, `NSTextContentStorage`, a display link, and fading text parts. `ipsw swift-dump --type Configuration` identifies its configuration fields, including `animationDuration`, `advanceDuration`, `flushDurationThreshold`, `flushMultiplier`, `frameRate`, and `timingCurve`.

The values and call sites selecting the active configuration have not yet been recovered. IDA metadata references are present at `0xb4f4a80` (configuration descriptor) and `0x7cea6d4` (metadata accessor); neither establishes the animation duration. The app's current SwiftStreamingMarkdown dependency defaults its optional incremental fade to off and hard-codes 0.5 seconds when enabled. That value has not been verified against ChatGPT.
