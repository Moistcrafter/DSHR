# App TODO

Planning backlog only. No item below is implemented by this document. Match the observed iMessage, ChatGPT, and DSH behavior where requested, and verify against the real DSH and simulator. Keep unresolved decisions explicit; do not treat suggestions here as approved requirements.

## Conversation and agent interaction

- [ ] **User questions:** Present agent requests for user input in the conversation, support all question and response types exposed by DSH, and submit answers to the correct request. Preserve pending questions and answers across updates and reconnects. Confirm the exact DSH parity and any iOS-specific presentation.
- [ ] **Permission prompts:** Show the actual pending approval request, relevant action and available choices; submit the selected response to DSH and reflect its resulting state. Handle multiple, expired, and restored requests. Confirm which approval choices and persistence rules DSH exposes.
- [ ] **Message editing:** Support editing messages with the appropriate entry, save, cancel, and error states. Confirm which messages and attachment types are editable, and how edits affect later turns and running work.
- [ ] **Agent message bottom controls:** Add the appropriate actions beneath agent responses, preserving state and accessibility. Confirm the required controls and whether they match ChatGPT, DSH, or both.
- [ ] **New chat and model info tools:** Provide the appropriate actions to create a chat and inspect model information; use the real backend and surface failures. Confirm their placement and which model details to show.
- [ ] **Chronological event and attachment ordering:** Preserve the backend's actual ordering of user messages, attachments, assistant updates, and working events, including steering and streaming. Investigate the screenshots showing an attachment after an assistant response. Verify the intended order against DSH rather than sorting by display type.
- [ ] **Show less / show more:** Animate changes between truncated and expanded text without losing position, reordering content, or abruptly resizing the viewport. Confirm which content types and truncation limits use these controls.
- [ ] **Chat title:** Use consistent title sizing and a smooth fade/truncation treatment across navigation states, widths, and supported text sizes; avoid clipping neighboring controls.
- [ ] **Intro placeholder:** Add the intended empty-chat or introductory placeholder, including its text, visibility conditions, and transitions. Confirm the desired wording and where it appears.

## Attachments, files, and links

- [ ] **Attachment support:** Complete selection, staging, upload, display, preview, removal, and failure/retry behavior using real file bytes and the real DSH gateway. Verify supported formats, multiple attachments, and interaction with drafts. Confirm whether images, video, audio, documents, folders, and other types are all in scope.
- [ ] **Attachment order:** Preserve the intended order through picker selection, composer insertion, upload, and transcript rendering, including mixed types and text between attachments. Confirm whether order follows selection order, composer placement, or another rule.
- [ ] **Attachment correctness in screenshots:** Investigate whether the illustrated 20-byte ZIP was only the deliberate reference fixture or whether a real attachment was replaced or corrupted. Verify uploaded content end to end when authorized; do not infer a production upload failure solely from the fixture.
- [ ] **Diff and file viewer safe areas:** Let the viewer background extend into safe areas while padding content and controls so they remain visible and usable.
- [ ] **Sticky expanded file diff:** Keep the relevant expanded diff affordance accessible while scrolling, without obscuring content or breaking collapse. Confirm which header or controls should stick and when.
- [ ] **Link tapping:** Open the correct destination for web links and local or remote file links; preserve the intended in-app versus external behavior and handle unavailable files and errors. Confirm desired destinations and browser behavior.

## Markdown, math, and code

- [ ] **Markdown renderer and pipeline:** Trace the reference rendering pipeline and improve headings, inline styles, links, lists, dividers, tables, code, and streaming updates. Preserve the established visual appearance and native behavior where possible; support agent-produced variants without losing content.
- [ ] **LaTeX rendering and layout:** Fix inline and display math, delimiter variants (`$…$`, `$$…$$`, `\(…\)`, and `\[…\]`), centering, sizing, overflow, selection, and streaming behavior. Investigate equations rendered outside the viewport or with broken layout; retain KaTeX as requested.
- [ ] **Reliable LaTeX highlighting:** Keep math syntax recognition consistent across agents, partial streaming input, mixed Markdown/code, and completed messages; avoid displaying delimiter characters incorrectly or misclassifying normal text.
- [ ] **Syntax highlighting:** Expand language coverage and keep highlighting correct for partial and completed code, large blocks, both appearances, and selection. Confirm which additional languages are priorities.
- [ ] **Loading performance:** Profile the real long, math-heavy conversation, particularly offscreen LaTeX and main-thread stalls. Reduce unnecessary work while keeping content and layout ready when visible; measure before and after in the simulator. Preserve selection and the existing renderer's appearance.

## Scrolling, work progress, and animations

- [ ] **Far scrolling:** Fix jumps, missing or late content, and inaccurate position when navigating long conversations or using jump-to-bottom. Verify long-distance scrolling in both directions with fully loaded and streaming content.
- [ ] **Viewport sizing and spacing:** Generalize sizing, initial layout, insets, and spacing so content does not appear in stages, leave unexplained gaps, or move the reader unexpectedly. Preserve position across inserts, image/math sizing, and edits.
- [ ] **Nested scrolling:** Fix gesture handoff, position reporting, abrupt movements, jumping, rendering, and disclosure interactions between the transcript, work-progress views, code, math, and other nested scroll views.
- [ ] **Work-progress thinking:** Make very long thinking disclosures expand and collapse smoothly without freezing, leaving empty space, shifting the viewport, or collapsing the entire work process unexpectedly. Optimize initial loading and updates.
- [ ] **Soft edges and disclosures:** Generalize edge fades so they appear only where more content exists, transition smoothly between soft and hard edges, and do not occlude sticky controls. Use consistent height-only disclosure entry, expansion, and collapse transitions; keep rules attached to the animated viewport.
- [ ] **Goal status transitions:** Animate actual goal state changes and associated accessory content smoothly without sending goal controls as chat messages or causing layout jumps. Confirm the relevant DSH states and transition behavior.

## Composer and controls

- [ ] **Multiline composer:** Fix the conditions for expansion, transitions, handoff, and reliability; preserve the original send animation and text continuity. Show the expand affordance at four lines, as previously requested, and verify single-line, multiline, attachments, keyboard, and failed-send cases.
- [ ] **Enlarge affordance and ruling:** Correct the expand icon's placement and the relevant rule alignment/height during layout and animation. Confirm which rule is meant if there are multiple candidates.
- [ ] **Message bubble sizing:** Remove excess height and make bubbles size correctly for content and Dynamic Type, including multiline and attachments. Compare with the iMessage reference.
- [ ] **Bottom text and Dynamic Type:** Fix the specified bottom text change and text-size behavior, preserving alignment and avoiding expensive recalculation. Confirm which bottom text and state change are intended.
- [ ] **Dynamic Type lag:** Profile and remove unnecessary work when text size changes; preserve scrolling position, readable controls, and correct layout.
- [ ] **Picker and balloon improvements:** Improve the requested pickers and balloon behavior against the appropriate reference. Confirm which pickers and which balloon states are in scope.
- [ ] **Toolbar, toggles, controls, and navigation:** Make toolbar actions, toggle states, control placement, and navigation coherent and functional across the app. Confirm the missing or incorrect controls and target navigation patterns.
- [ ] **Haptics:** Add appropriate system haptics for relevant interactions, matching platform conventions and respecting system settings. Confirm the interactions that should produce feedback.

## Models, goals, settings, and connections

- [ ] **Compact model picker:** Make the model picker compact and tidy while keeping model names, selection, availability, and accessibility clear. Confirm the layout and supported providers.
- [ ] **Reasoning effort picker:** Expose supported reasoning levels with the correct available options and selected state; apply changes at the intended scope. Confirm whether the setting is per message, per chat, or global.
- [ ] **Settings:** Add the necessary settings and persistent state, with clear defaults and backend integration where applicable. Confirm the settings list and whether preferences are local, account-wide, or per chat.
- [ ] **Project and session properties:** Allow the intended project and session properties to be viewed and changed through supported DSH operations, with accurate state and errors. Confirm which properties and actions are required.
- [ ] **Goal styling:** Correct goal accessory styling, spacing, truncation, control sizing, and appearance in light and dark modes; preserve direct goal manipulation.
- [ ] **Connection stability:** Improve real DSH backend connection, reconnection, state restoration, error reporting, and delivery reliability. Preserve drafts and distinguish server receipt from send animation. Confirm desired offline and retry behavior.
- [ ] **Setup process:** Improve first-run connection and setup, including clear connection status, error recovery, and relaunch behavior. Confirm supported gateway discovery, sign-in, and setup destinations.
- [ ] **Accounts:** Define and implement account handling, switching, persistence, and sign-in/sign-out as supported by the backend. Confirm account types, providers, and required capabilities.
- [ ] **OpenIntelligentUI:** Investigate the intended integration and its supported APIs, then document and implement the agreed scope. Confirm what role it should play and any reference implementation.

## Platform, design, and architecture

- [ ] **Human Interface Guidelines:** Review interactions, accessibility, controls, navigation, and platform behavior against Apple's HIG while retaining explicitly requested reference behavior. Confirm how to resolve any conflicts.
- [ ] **iPad, iPhone Duo, and possibly watch:** Adapt layout, multitasking, navigation, input, and resizing for the agreed devices. Confirm supported device/OS targets and whether watch is required.
- [ ] **iMessage reconstruction:** Trace the relevant iMessage binary and runtime behavior exhaustively enough to establish constructors, value derivations, state changes, layout, and transitions; retain evidence and compare against the reference on agreed simulator/device builds.
- [ ] **Refactor:** Consolidate duplicated or special-case logic only after identifying shared invariants and preserving behavior. Prioritize the composer, transcript/scrolling, disclosure animations, attachment rendering, and DSH state handling. Confirm any additional boundaries or priorities.

## Open decisions

Answers to the questions sent in this chat should be incorporated here before dependent work begins. Until then, entries that ask for confirmation describe areas to investigate, not decisions already made.
