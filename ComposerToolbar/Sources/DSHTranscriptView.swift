import iosMath
import SwiftUI
import SwiftStreamingMarkdown
import RillUI
import RillCore
import QuickLook

private struct DSHPreparedMarkdownKey: EnvironmentKey {
    static let defaultValue: [String: [DSHMarkdownSection]] = [:]
}
private struct DSHPreparedImagesKey: EnvironmentKey {
    static let defaultValue: [String: Data] = [:]
}

private extension EnvironmentValues {
    var dshPreparedMarkdown: [String: [DSHMarkdownSection]] {
        get { self[DSHPreparedMarkdownKey.self] }
        set { self[DSHPreparedMarkdownKey.self] = newValue }
    }
    var dshPreparedImages: [String: Data] {
        get { self[DSHPreparedImagesKey.self] }
        set { self[DSHPreparedImagesKey.self] = newValue }
    }
}

struct DSHTranscriptView: View {
    let model: DSHTurns
    var followsGateway = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var scroll = DSHScrollController(jumpThreshold: 32, followThreshold: 50, requiresScrollIntentForJump: true)
    @State private var requestedOlder = false
    @State private var preparedMarkdown: [String: [DSHMarkdownSection]] = [:]
    @State private var preparedImages: [String: Data] = [:]
    @State private var preparedInitial = false

    var body: some View {
        Group {
            if model.loading || (!preparedInitial && (model.hasSnapshot || model.error == nil)) {
                VStack(alignment: .leading, spacing: 20) {
                    Spacer()
                    HStack {
                        Spacer(minLength: 90)
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(height: 44)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(height: 14)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(width: 260, height: 14)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(width: 180, height: 14)
                    }
                    HStack {
                        Spacer(minLength: 130)
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(height: 36)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(height: 14)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(uiColor: .secondarySystemFill))
                            .frame(width: 220, height: 14)
                    }
                }
                .modifier(DSHShimmer())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding()
                .accessibilityLabel("Loading conversation")
            } else {
                transcript
            }
        }
        .background(Color(uiColor: .systemBackground))
        .tint(.secondary)
        .task { if followsGateway { await model.connect() } }
        .task(id: model.hasSnapshot) {
            guard model.hasSnapshot, !preparedInitial else { return }
            var texts = model.turns.flatMap { $0.activity.filter { $0.kind == .commentary }.map(\.output) }
            if let live = model.active?.markdown, !live.isEmpty { texts.append(live) }
            let result = await DSHMarkdownPreparer.prepareBatch(
                texts: texts,
                model: model,
                category: UIContentSizeCategory(dynamicTypeSize),
                existingMarkdown: [:],
                existingImages: [:]
            )
            guard !Task.isCancelled else { return }
            preparedMarkdown = result.markdown
            preparedImages = result.images
            preparedInitial = true
        }
    }

    private var transcript: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(transcriptItems) { item in
                    switch item {
                    case .turn(let turn):
                        let isLatest = turn.id == model.turns.last?.id
                        DSHTurnView(turn: turn, attempt: model.active?.turn == turn.id ? model.active : nil,
                                    isLatest: isLatest, model: model,
                                    disclosureMaxHeight: scroll.viewportHeight / 2)
                            .frame(minHeight: isLatest && model.isRunning ? max(0, scroll.viewportHeight - 140) : 0,
                                   alignment: .topLeading)
                            .id(item.id)
                    case .prompt(_, _, let text, let requestID, let attachments):
                        promptRow(text, requestID: requestID, attachments: attachments)
                    }
                }
                if let error = model.error {
                    Label(error, systemImage: "wifi.exclamationmark").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.top)
            .padding(.bottom, 52)
        }
        .dshManagedScroll(scroll)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .scrollClipDisabled()
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            scroll.onNearTop = { previous, offset in
                handleNearTop(previous: previous, offset: offset)
            }
        }
        .overlay(alignment: .bottom) {
            Group {
                if scroll.showsJumpButton {
                    Button {
                        scroll.scrollToBottom(animation: DSHMotion.jump(reduceMotion: reduceMotion))
                    } label: {
                        SwiftUI.Image(systemName: "arrow.down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 28, height: 28)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Jump to latest")
                    .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            }
            .animation(DSHMotion.edgeFade(reduceMotion: reduceMotion), value: scroll.showsJumpButton)
        }
        .onChange(of: model.active?.nextIndex) {
            scroll.followTailIfActive()
        }
        .onChange(of: model.turns.last?.activity.count) {
            scroll.followTailIfActive()
        }
        .onChange(of: model.latestAcceptedSendID) {
            scroll.scrollToBottom(animation: DSHMotion.sendSpring(reduceMotion: reduceMotion))
        }
        .disclosureGroupStyle(DSHTimelineDisclosureStyle())
        .environment(\.dshPreparedMarkdown, preparedMarkdown)
        .environment(\.dshPreparedImages, preparedImages)
    }

    private func handleNearTop(previous: CGFloat, offset: CGFloat) {
        if offset > 240 && requestedOlder { requestedOlder = false }
        let overscrolled = offset < -1 && previous >= -1
        guard offset <= 240, offset < previous,
              (!requestedOlder || overscrolled), model.hasOlderHistory, !model.loadingOlder else { return }
        requestedOlder = true
        scroll.beginPrepend()
        Task {
            let loaded = await model.loadOlderHistory(prepare: { texts in
                let result = await DSHMarkdownPreparer.prepareBatch(
                    texts: texts,
                    model: model,
                    category: UIContentSizeCategory(dynamicTypeSize),
                    existingMarkdown: preparedMarkdown,
                    existingImages: preparedImages
                )
                preparedMarkdown = result.markdown
                preparedImages = result.images
            })
            if loaded { scroll.commitPrepend() }
            else { scroll.endPrepend() }
        }
    }

    private enum TranscriptItem: Identifiable {
        case turn(DSHTurn)
        case prompt(id: String, sequence: Int, text: String, requestID: String?, attachments: [DSHRemote.UploadAttachment])

        var id: String {
            switch self {
            case .turn(let turn): "turn-\(turn.id)"
            case .prompt(let id, _, _, _, _): "prompt-\(id)"
            }
        }

        var sequence: Int {
            switch self {
            case .turn(let turn): turn.firstSequence
            case .prompt(_, let sequence, _, _, _): sequence
            }
        }
    }

    private var transcriptItems: [TranscriptItem] {
        let recorded = model.inboxPrompts.map { prompt in
            TranscriptItem.prompt(id: prompt.requestID ?? prompt.id, sequence: prompt.sequence,
                                  text: prompt.text, requestID: prompt.requestID, attachments: [])
        }
        let accepted = model.acceptedPrompts.map { prompt in
            TranscriptItem.prompt(id: prompt.id, sequence: .max, text: prompt.text,
                                  requestID: prompt.id, attachments: prompt.attachments)
        }
        return (recorded + model.turns.map(TranscriptItem.turn) + accepted).sorted { $0.sequence < $1.sequence }
    }

    private func promptRow(_ text: String, requestID: String?, attachments: [DSHRemote.UploadAttachment] = []) -> some View {
        HStack {
            Spacer(minLength: 36)
            VStack(alignment: .trailing, spacing: 6) {
                ForEach(attachments) { attachment in
                    if attachment.isImage, let image = UIImage(data: attachment.data) {
                        DSHPhotoImage(image: image, data: attachment.data, label: attachment.name)
                            .frame(maxWidth: 240, maxHeight: 240)
                    } else {
                        Label(attachment.name, systemImage: "doc.fill")
                            .font(.subheadline)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                if !text.isEmpty {
                    DSHPromptBubble(text: text, requestID: requestID, model: model)
                }
            }
        }
    }
}

private struct DSHTurnView: View {
    let turn: DSHTurn
    let attempt: DSHTurns.Attempt?
    let isLatest: Bool
    let model: DSHTurns
    let disclosureMaxHeight: CGFloat
    @State private var changeSummary: (sequence: Int, value: DSHChangeSummary)?
    @State private var isBranching = false
    @State private var branchError: String?

    private var working: Bool { isLatest && turn.ended == nil && (turn.started != nil || attempt != nil) }
    private enum Segment: Identifiable {
        case work(id: String, activities: [DSHTurn.Activity], started: Date?, ended: Date?, working: Bool, reasoning: String?)
        case reply(id: String, markdown: String)
        case prompt(id: String, text: String, requestID: String?)

        case command(DSHTurn.Activity)
        case context(DSHTurn.Activity)

        var id: String {
            switch self {
            case .work(let id, _, _, _, _, _), .reply(let id, _), .prompt(let id, _, _): id
            case .command(let activity), .context(let activity): activity.id
            }
        }
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        var activities: [DSHTurn.Activity] = []
        var key = "turn-\(turn.id)"
        var started = turn.started
        func appendActivities(ended: Date?) {
            guard !activities.isEmpty else { return }
            if activities.contains(where: { $0.kind != .context }) {
                result.append(.work(id: key, activities: activities, started: started,
                                    ended: ended, working: false, reasoning: nil))
            } else {
                result.append(contentsOf: activities.map { .context($0) })
            }
        }
        for activity in turn.activity {
            if activity.kind == .commentary || activity.kind == .prompt || activity.kind == .command {
                appendActivities(ended: activity.timestamp)
                if activity.kind == .prompt {
                    result.append(.prompt(id: activity.id, text: activity.output, requestID: activity.requestID))
                } else if activity.kind == .command {
                    result.append(.command(activity))
                } else {
                    result.append(.reply(id: activity.id, markdown: activity.output))
                }
                activities.removeAll(keepingCapacity: true)
                key = "after-\(activity.id)"
                started = activity.timestamp
            } else {
                activities.append(activity)
            }
        }

        let recorded = Set(turn.activity.map(\.id))
        let liveTools = attempt?.tools.filter { !recorded.contains($0.id) } ?? []
        let reasoning = attempt?.reasoning
        if let attempt, !attempt.markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if !activities.isEmpty || reasoning?.isEmpty == false {
                result.append(.work(id: key, activities: activities, started: started,
                                    ended: nil, working: false, reasoning: reasoning))
            }
            result.append(.reply(id: "live-reply-\(attempt.id)", markdown: attempt.markdown))
            if !liveTools.isEmpty {
                result.append(.work(id: "after-live-\(attempt.id)", activities: liveTools, started: nil,
                                    ended: nil, working: working, reasoning: nil))
            }
        } else if !working && liveTools.isEmpty && reasoning?.isEmpty != false && activities.allSatisfy({ $0.kind == .context }) {
            appendActivities(ended: turn.ended)
        } else if working || !activities.isEmpty {
            result.append(.work(id: key, activities: activities + liveTools, started: started,
                                ended: turn.ended, working: working, reasoning: reasoning))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(turn.prompts.indices, id: \.self) { index in
                HStack {
                    Spacer(minLength: 36)
                    DSHPromptBubble(text: turn.prompts[index], requestID: turn.promptRequestIDs[index], model: model)
                }
            }
            ForEach(segments) { segment in
                switch segment {
                case .work(let id, let activities, let started, let ended, let working, let reasoning):
                    DSHWorkGroup(id: id, timelineActivities: activities, started: started, ended: ended,
                                 working: working, reasoning: reasoning, model: model,
                                 disclosureMaxHeight: disclosureMaxHeight, turnFinished: turn.ended != nil)
                case .command(let activity):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if activity.failed == nil {
                            ProgressView().controlSize(.small)
                                .accessibilityHidden(true)
                        } else {
                            SwiftUI.Image(systemName: activity.failed == true ? "exclamationmark.circle" : "terminal")
                                .accessibilityHidden(true)
                        }
                        Text(activity.title)
                        if !activity.output.isEmpty {
                            Text("·").accessibilityHidden(true)
                            Text(activity.output).lineLimit(1).truncationMode(.tail).textSelection(.enabled)
                        }
                    }
                    .font(.system(size: 14))
                    .foregroundStyle(dshThinkingTextColor)
                case .context(let activity):
                    DSHActivityView(activity: activity, model: model, maxContentHeight: disclosureMaxHeight)
                case .reply(let id, let markdown):
                    DSHStreamingMarkdown(markdown: markdown, model: model, animateText: id.hasPrefix("live-reply-"))
                case .prompt(_, let text, let requestID):
                    HStack {
                        Spacer(minLength: 36)
                        DSHPromptBubble(text: text, requestID: requestID, model: model)
                    }
                }
            }
            ForEach(turn.images) { attachment in
                DSHAttachmentView(attachment: attachment, model: model)
            }
            if let reason = turn.endReason, reason == "error" || reason == "cancelled" {
                Label(reason == "error" ? (turn.failureMessage ?? "Turn failed") : "Stopped",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
            }
            if let changeSummary, changeSummary.sequence == turn.changesSequence,
               !changeSummary.value.files.isEmpty {
                DSHChangesView(summary: changeSummary.value, sequence: changeSummary.sequence, model: model)
            }
            if !turn.presentedFiles.isEmpty {
                DSHStreamingMarkdown(markdown: "", model: model, presentedFiles: turn.presentedFiles)
            }
            /*
            if turn.ended != nil && !turn.markdown.isEmpty {
                HStack(spacing: 2) {
                    Button { UIPasteboard.general.string = turn.markdown } label: {
                        SwiftUI.Image(systemName: "square.on.square").frame(width: 26, height: 26)
                    }
                        .accessibilityLabel("Copy Response")
                    Button(action: branch) { SwiftUI.Image(systemName: "arrow.branch").frame(width: 26, height: 26) }
                        .accessibilityLabel("Branch in New Chat")
                        .disabled(model.branch == nil || turn.endSequence == nil || isBranching)
                    if let ended = turn.ended {
                        Text(ended, style: .time).font(.caption).padding(.leading, 4)
                    }
                }
                .font(.system(size: 14))
                .buttonStyle(.plain)
                .foregroundStyle(Color(uiColor: UIColor { traits in
                    UIColor(white: (traits.userInterfaceStyle == .dark ? 175 : 143) / 255.0, alpha: 1)
                }))
            }
            */
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .zIndex(turn.activity.contains { $0.requestID.flatMap { model.confirmedSendSources[$0] } != nil } ? 1 : 0)
        .alert("Couldn’t Branch Chat", isPresented: Binding(
            get: { branchError != nil }, set: { if !$0 { branchError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(branchError ?? "")
        }
        .task(id: turn.changesSequence) {
            guard let sequence = turn.changesSequence, changeSummary?.sequence != sequence else { return }
            let result = try? await model.remote.changes(sessionID: model.sessionID, seq: sequence)
            guard !Task.isCancelled, let result else { return }
            changeSummary = (sequence, result)
        }
    }

    private func branch() {
        guard let execute = model.branch, let sequence = turn.endSequence, !isBranching else { return }
        isBranching = true
        Task {
            defer { isBranching = false }
            do {
                try await execute(sequence)
            } catch {
                branchError = error.localizedDescription
            }
        }
    }

}

private struct DSHWorkGroup: View {
    let id: String
    let timelineActivities: [DSHTurn.Activity]
    let started: Date?
    let ended: Date?
    let working: Bool
    let reasoning: String?
    let model: DSHTurns
    let disclosureMaxHeight: CGFloat
    let turnFinished: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var timelineScroll = DSHScrollController(jumpThreshold: 1, followThreshold: 40, requiresScrollIntentForJump: false)
    @State private var timelineHasPinnedHeader = false
    @State private var expanded = false

    private var activeTool: DSHTurn.Activity? {
        timelineActivities.last { $0.kind == .tool && $0.failed == nil }
    }

    private var thinking: Bool { working && activeTool == nil && reasoning?.isEmpty == false }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            workTimeline
        } label: {
            if working {
                workingStatus.modifier(DSHShimmer())
            } else {
                status(at: ended ?? .now)
            }
        }
        .onChange(of: turnFinished) { previous, current in
            if !previous && current {
                withAnimation(DSHMotion.disclosure(reduceMotion: reduceMotion)) { expanded = false }
            }
        }
    }

    private var workTimeline: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(timelineActivities.enumerated()), id: \.element.id) { index, activity in
                    DSHActivityView(activity: activity, model: model)
                        .disclosureGroupStyle(DSHTimelineDisclosureStyle(
                            fadesContentBelow: timelineScroll.hasContentAbove,
                            timelineSpace: id
                        ))
                        .padding(.leading, activity.parent == nil ? 0 : 16)
                        .overlay(alignment: .topLeading) {
                            if activity.parent != nil {
                                GeometryReader { geometry in
                                    Rectangle().fill(dshThinkingTextColor.opacity(0.4))
                                        .frame(width: 1, height: geometry.size.height + (index + 1 < timelineActivities.count && timelineActivities[index + 1].parent == activity.parent ? 8 : 0))
                                        .offset(x: 5)
                                }
                                .allowsHitTesting(false)
                            }
                        }
                        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity))
                }
                if let reasoning, !reasoning.isEmpty {
                    DSHActivityView(activity: .init(id: "streaming-reasoning-\(id)",
                                                   kind: .reasoning, title: "Think", output: reasoning),
                                    model: model, isStreaming: working)
                        .disclosureGroupStyle(DSHTimelineDisclosureStyle(
                            fadesContentBelow: timelineScroll.hasContentAbove,
                            timelineSpace: id
                        ))
                        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(DSHMotion.disclosure(reduceMotion: reduceMotion), value: timelineActivities.map(\.id))
            .animation(DSHMotion.disclosure(reduceMotion: reduceMotion), value: reasoning?.isEmpty)
            .padding(.leading, 12)
        }
        .dshManagedScroll(timelineScroll)
        .onAppear { timelineScroll.scrollToBottom() }
        .coordinateSpace(name: id)
        .onPreferenceChange(DSHPinnedDisclosureHeader.self) { timelineHasPinnedHeader = $0 }
        .frame(maxHeight: disclosureMaxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .mask {
            GeometryReader { geometry in
                let edgeHeight = geometry.size.height * 0.04
                VStack(spacing: 0) {
                    scrollEdgeFade(active: timelineScroll.hasContentAbove && !timelineHasPinnedHeader, edge: .top)
                        .frame(height: edgeHeight)
                    Color.black
                    scrollEdgeFade(active: timelineScroll.hasContentBelow && !(working && timelineScroll.followsTail), edge: .bottom)
                        .frame(height: edgeHeight)
                }
            }
        }
    }

    private func scrollEdgeFade(active: Bool, edge: UnitPoint) -> some View {
        LinearGradient(colors: [.clear, .black], startPoint: edge,
                       endPoint: edge == .top ? .bottom : .top)
            .overlay {
                Color.black.opacity(active ? 0 : 1)
                    .animation(DSHMotion.edgeFade(reduceMotion: reduceMotion), value: active)
            }
    }

    private var workingStatus: some View {
        HStack(spacing: 4) {
            Text(activeTool?.title ?? (thinking ? "Thinking" : "Working"))
                .lineLimit(1)
            if !thinking, let started = started {
                TimelineView(.periodic(from: started, by: 1)) { context in
                    Text(Self.elapsedLabel(seconds: max(0, Int(context.date.timeIntervalSince(started)))))
                }
                .monospacedDigit()
                .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private func status(at now: Date) -> some View {
        let label = started.map { start in
            "Worked for \(Self.elapsedLabel(seconds: max(0, Int(now.timeIntervalSince(start)))))"
        } ?? "Work timeline"
        return Text(label).lineLimit(1).truncationMode(.tail)
    }

    private static func elapsedLabel(seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds],
                                                    width: .narrow, maximumUnitCount: 2))
    }
}

private struct DSHPromptBubble: View {
    let text: String
    let requestID: String?
    let model: DSHTurns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flightStarted = false
    private var confirmedSource: CGRect? {
        requestID.flatMap { model.confirmedSendSources[$0] }
    }

    var body: some View {
        TranscriptBalloon(text: text)
            .accessibilityLabel(Text(verbatim: text))
            .contextMenu {
                Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
            }
            .opacity(confirmedSource != nil ||
                     requestID.map { model.unconfirmedSends.contains($0) } == true ? 0 : 1)
            .background {
                if let requestID, let source = confirmedSource {
                    DSHPromptFlightAnchor { target in
                        guard model.confirmedSendSources[requestID] == source else { return }
                        if !reduceMotion, let entry = model.sendEntryView,
                           CKTranscriptBalloonCell.animateSend(from: source, to: target, text: text, behind: entry,
                                                              completion: { model.finishSendAnimation(requestID) }) {
                            flightStarted = true
                            return
                        }
                        model.finishSendAnimation(requestID)
                    }
                }
            }
    }
}

private struct TranscriptBalloon: UIViewRepresentable {
    let text: String

    func makeUIView(context: Context) -> CKTextBalloonView {
        CKTextBalloonView(frame: .zero, outgoing: true, text: text)
    }

    func updateUIView(_ balloon: CKTextBalloonView, context: Context) {
        if balloon.messageText != text { balloon.reuse(text: text) }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CKTextBalloonView, context: Context) -> CGSize? {
        uiView.measuredSize(maximumWidth: max(1, proposal.width ?? .greatestFiniteMagnitude))
    }
}

private struct DSHPromptFlightAnchor: UIViewRepresentable {
    let ready: (UIView) -> Void

    func makeUIView(context: Context) -> Anchor {
        Anchor()
    }

    func updateUIView(_ view: Anchor, context: Context) {
        guard !view.started else { return }
        view.ready = ready
        view.setNeedsLayout()
    }

    final class Anchor: UIView {
        var ready: ((UIView) -> Void)?
        var started = false

        override func layoutSubviews() {
            super.layoutSubviews()
            guard !started, window != nil, !bounds.isEmpty, let ready else { return }
            started = true
            self.ready = nil
            DispatchQueue.main.async { [weak self] in
                if let self { ready(self) }
            }
        }
    }
}

private struct DSHActivityView: View {
    let activity: DSHTurn.Activity
    let model: DSHTurns
    var isStreaming = false
    var maxContentHeight: CGFloat? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    private var reasoningSummary: String {
        var text = activity.output
        if text.hasPrefix("<signature>") {
            guard let end = text.range(of: "</signature>") else { return "" }
            text = String(text[end.upperBound...]).drop(while: { $0 == "\n" || $0 == "\r" }).description
        } else if "<signature>".hasPrefix(text), text.hasPrefix("<") {
            return ""
        }
        if !isStreaming {
            return String(text.prefix { !$0.isNewline }).replacingOccurrences(of: "**", with: "")
        }
        let separator = try! NSRegularExpression(pattern: "\\r?\\n(?:[\\t ]*\\r?\\n)+")
        let matches = separator.matches(in: text, range: NSRange(text.startIndex..., in: text))
        var summary = ""
        var start = text.startIndex
        for match in matches {
            guard let range = Range(match.range, in: text) else { continue }
            let paragraph = text[start..<range.upperBound]
            guard let newline = paragraph.firstIndex(of: "\n") else { continue }
            let line = paragraph[..<newline].trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { summary = line }
            start = range.upperBound
        }
        if let newline = text[start...].firstIndex(of: "\n") {
            let line = text[start..<newline].trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { summary = line }
        }
        return summary.replacingOccurrences(of: "**", with: "")
    }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            Group {
                if let maxContentHeight {
                    DSHBoundedScrollBox(maxHeight: maxContentHeight) {
                        activityDetails
                    }
                } else {
                    activityDetails
                }
            }
        } label: {
            HStack(spacing: 8) {
                Label {
                    if isStreaming || (activity.kind == .tool && activity.failed == nil) {
                        Text(activityDisplayTitle)
                            .lineLimit(1)
                            .modifier(DSHShimmer())
                    } else {
                        Text(activityDisplayTitle)
                            .lineLimit(1)
                            .foregroundStyle(activity.failed == true ? Color.red : dshThinkingTextColor)
                    }
                } icon: {
                    SwiftUI.Image(systemName: activityIcon)
                }
                if activity.kind == .reasoning, !expanded, !reasoningSummary.isEmpty {
                    Text("·")
                    Text(reasoningSummary)
                        .id(reasoningSummary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .transition(.blurReplace)
                }
                if !expanded, activity.toolName == "compact", !activity.output.isEmpty {
                    Text(activity.output).lineLimit(1)
                }
                Spacer()
                if activity.kind == .tool {
                    if let failed = activity.failed {
                        Text(failed ? "Failed" : "Completed").font(.caption)
                            .foregroundStyle(dshThinkingTextColor)
                    } else {
                        Text("Running").font(.caption).modifier(DSHShimmer())
                    }
                }
            }
            .animation(reduceMotion ? nil : .default, value: reasoningSummary)
        }
        .onChange(of: activity.failed) { previous, current in
            if activity.kind == .tool && previous == nil && current != nil {
                withAnimation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0)) { expanded = false }
            }
        }
    }

    private var activityDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !activity.input.isEmpty {
                output(activity.input, showsCopy: true)
            }
            if !activity.output.isEmpty {
                if activity.kind == .tool { output(activity.output) }
                else if activity.kind == .reasoning {
                    DSHStreamingMarkdown(markdown: activity.output, model: model, foreground: dshThinkingTextColor)
                } else {
                    Text(activity.output).foregroundStyle(dshThinkingTextColor).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ForEach(activity.images) { attachment in
                DSHAttachmentView(attachment: attachment, model: model)
            }
            if activity.input.isEmpty && activity.output.isEmpty && activity.images.isEmpty {
                Text("No details available").foregroundStyle(dshThinkingTextColor)
            }
        }
        .padding(.vertical, 6)
        .padding(.leading, activity.kind == .context ? 12 : 0)
    }

    private var activityDisplayTitle: String {
        if activity.kind == .reasoning { return "Think" }
        if activity.kind == .tool, let name = activity.toolName {
            if name.hasPrefix("mcp__") {
                return activity.title.contains("Tool call") ? activity.title : "Tool call · \(name)"
            }
            if name == "skill" || name == "load_skill" || name == "use_skill" {
                return activity.title.hasPrefix("Skill") ? activity.title : "Skill · \(activity.title)"
            }
            if name == "code" || name == "code_run" || name == "run_code" {
                return activity.title.hasPrefix("Code") ? activity.title : "Code · \(activity.title)"
            }
        }
        return activity.title
    }

    private var activityIcon: String {
        switch activity.kind {
        case .tool:
            if let name = activity.toolName {
                if name.hasPrefix("mcp__") { return "sparkles" }
                switch name {
                case "code", "code_run", "run_code": return "number"
                case "skill", "load_skill", "use_skill": return "sparkles.rectangle.stack"
                case "edit", "apply_patch", "write_file": return "pencil"
                case "web_search", "web_fetch": return "globe"
                case "job_list", "job_output": return "list.bullet"
                default: return "terminal"
                }
            }
            return "terminal"
        case .context: return "square.and.arrow.down"
        case .reasoning: return "atom"
        case .command: return "terminal"
        case .commentary, .prompt: return "atom"
        }
    }

    private func output(_ text: String, showsCopy: Bool = false) -> some View {
        ScrollView(.horizontal) {
            Text(verbatim: text)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .padding(8)
        }
        .frame(maxWidth: .infinity, minHeight: showsCopy ? 44 : nil, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .topTrailing) {
            if showsCopy {
                Button {
                    UIPasteboard.general.string = text
                } label: {
                    SwiftUI.Image(systemName: "square.on.square")
                        .font(.caption)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Copy Input")
            }
        }
    }
}

private struct DSHChangesView: View {
    let summary: DSHChangeSummary
    let sequence: Int
    let model: DSHTurns
    @State private var expanded = false
    @State private var selectedDiff: (file: DSHChangeSummary.File, diff: String)?
    @State private var loadingFileID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.28, bounce: 0)) { expanded.toggle() }
            } label: {
              HStack(spacing: 12) {
                SwiftUI.Image(systemName: "doc.badge.plus")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .background(Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.07, alpha: 1) : UIColor(white: 0.84, alpha: 1) }), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text(summary.total == 1 ? "Edited \(summary.files.first?.display ?? "1 file")" : "Edited \(summary.total) files")
                        .lineLimit(1)
                    counts(added: summary.added, deleted: summary.deleted)
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(-1)
              }
              .padding(12)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(expanded ? "Hide edited files" : "Show edited files")
            DSHDisclosureContent(expanded: expanded, content: VStack(spacing: 0) {
                Divider()
                VStack(spacing: 0) {
                    ForEach(summary.files) { file in
                        Button {
                            openDiff(for: file)
                        } label: {
                            HStack {
                                Text(verbatim: file.display).lineLimit(1)
                                Spacer(minLength: 8)
                                if loadingFileID == file.id {
                                    ProgressView().controlSize(.small)
                                } else {
                                    counts(added: file.added, deleted: file.deleted)
                                }
                            }
                            .font(.subheadline)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            })
        }
        .background(Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.11, alpha: 1) : UIColor(white: 0.91, alpha: 1) }), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color(uiColor: .separator).opacity(0.4)))
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .sheet(isPresented: Binding(get: { selectedDiff != nil }, set: { if !$0 { selectedDiff = nil } })) {
            if let current = selectedDiff {
                NavigationStack {
                    ScrollView([.horizontal, .vertical]) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(current.diff.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                                let str = String(line)
                                Text(verbatim: str)
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(
                                        str.hasPrefix("+") && !str.hasPrefix("+++") ? Color.green :
                                        str.hasPrefix("-") && !str.hasPrefix("---") ? Color.red :
                                        str.hasPrefix("@@") ? Color.cyan : Color.primary
                                    )
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding()
                    }
                    .safeAreaPadding(.vertical)
                    .ignoresSafeArea()
                    .navigationTitle(current.file.display)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close", systemImage: "xmark") { selectedDiff = nil }
                        }
                    }
                }
            }
        }
    }

    private func openDiff(for file: DSHChangeSummary.File) {
        guard loadingFileID == nil else { return }
        loadingFileID = file.id
        Task {
            defer { loadingFileID = nil }
            let diff = (try? await model.remote.changeDiff(sessionID: model.sessionID, seq: sequence, path: file.path)) ?? ""
            selectedDiff = (file, diff.isEmpty ? "No diff available." : diff)
        }
    }

    private func counts(added: Int, deleted: Int) -> some View {
        HStack(spacing: 6) {
            Text("+\(added)").foregroundStyle(.green)
            Text("−\(deleted)").foregroundStyle(.red)
        }
        .monospacedDigit()
        .contentTransition(.numericText())
    }
}

private struct DSHAttachmentView: View {
    let attachment: DSHTurn.ImageAttachment
    let model: DSHTurns
    @State private var image: UIImage?
    @State private var imageData: Data?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                DSHPhotoImage(image: image, data: imageData, label: attachment.name)
            } else if failed {
                Label("Couldn’t load image", systemImage: "photo").foregroundStyle(.secondary)
            } else {
                Text(verbatim: attachment.name).modifier(DSHShimmer())
            }
        }
        .task {
            guard image == nil else { return }
            failed = false
            do {
                let data = try await model.remote.attachment(sessionID: model.sessionID, reference: attachment.reference)
                guard !Task.isCancelled else { return }
                image = UIImage(data: data)
                imageData = data
                failed = image == nil
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}

private struct DSHStreamingMarkdown: View {
    let markdown: String
    let model: DSHTurns
    var foreground: Color?
    var animateText = false
    var presentedFiles: [DSHTurn.PresentedFile] = []
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dshPreparedMarkdown) private var prepared
    @State private var filePreview: DSHFilePreview?
    @State private var showMarkdownSource = false
    @State private var fileError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
        if !markdown.isEmpty {
            DSHMarkdownStream(
                markdown: markdown,
                model: model,
                config: dshMarkdownConfig(for: UIContentSizeCategory(dynamicTypeSize), foreground: foreground, animateText: animateText),
                initial: foreground == nil ? prepared[markdown] ?? [] : []
            )
            .id(dynamicTypeSize)
        }
        ForEach(presentedFiles) { file in
            Button {
                if let url = URL(string: file.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "") {
                    _ = openFile(url)
                }
            } label: {
                HStack(spacing: 12) {
                    SwiftUI.Image(systemName: "doc")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .background(Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.07, alpha: 1) : UIColor(white: 0.84, alpha: 1) }), in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(URL(fileURLWithPath: file.path).lastPathComponent).lineLimit(1)
                        if !file.description.isEmpty { Text(file.description).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.11, alpha: 1) : UIColor(white: 0.91, alpha: 1) }), in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color(uiColor: .separator).opacity(0.4)))
        }
        }
            .environment(\.openURL, OpenURLAction { url in
                openFile(url)
            })
            .sheet(item: $filePreview, onDismiss: {
                filePreview = nil
                showMarkdownSource = false
            }) { preview in
                let isMarkdown = ["md", "markdown"].contains(preview.url.pathExtension.lowercased()) && preview.text != nil
                NavigationStack {
                    Group {
                        if isMarkdown, let text = preview.text {
                            if showMarkdownSource {
                                ScrollView([.horizontal, .vertical]) {
                                    Text(verbatim: text)
                                        .font(.system(.body, design: .monospaced))
                                        .textSelection(.enabled)
                                        .padding()
                                }
                                .safeAreaPadding(.vertical)
                                .ignoresSafeArea()
                            } else {
                                ScrollView {
                                    DSHMarkdownStream(markdown: text, model: model,
                                                      config: dshMarkdownConfig(for: UIContentSizeCategory(dynamicTypeSize), foreground: nil, animateText: false),
                                                      initial: [], relativeTo: (preview.workspacePath as NSString).deletingLastPathComponent)
                                        .id(preview.id)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding()
                                }
                                .environment(\.openURL, OpenURLAction { url in
                                    openFile(url, relativeTo: (preview.workspacePath as NSString).deletingLastPathComponent)
                                })
                                .scrollClipDisabled()
                                .safeAreaPadding(.vertical)
                                .ignoresSafeArea()
                            }
                        } else if QLPreviewController.canPreview(preview.url as NSURL) || preview.text == nil {
                            DSHFilePreviewController(url: preview.url)
                                .ignoresSafeArea()
                        } else {
                            ScrollView([.horizontal, .vertical]) {
                                Text(verbatim: preview.text ?? "")
                                    .font(.system(.body, design: .monospaced))
                                    .textSelection(.enabled)
                                    .padding()
                            }
                            .safeAreaPadding(.vertical)
                            .ignoresSafeArea()
                        }
                    }
                    .navigationTitle(preview.url.lastPathComponent)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close", systemImage: "xmark") { filePreview = nil }
                        }
                        if isMarkdown {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(
                                    showMarkdownSource ? "Show Rendered" : "Show Code",
                                    systemImage: showMarkdownSource ? "doc.richtext" : "chevron.left.forwardslash.chevron.right"
                                ) {
                                    showMarkdownSource.toggle()
                                }
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: preview.url) }
                    }
                }
            }
            .alert("Couldn’t Open File", isPresented: Binding(get: { fileError != nil }, set: { if !$0 { fileError = nil } })) {
                Button("OK", role: .cancel) { fileError = nil }
            } message: { Text(fileError ?? "") }
    }

    private func openFile(_ url: URL, relativeTo directory: String? = nil) -> OpenURLAction.Result {
        guard let path = model.workspaceImagePath(url.relativeString, relativeTo: directory) else { return .systemAction }
        Task {
            do {
                let data = try await model.remote.workspaceFile(path: path)
                let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
                let file = temporary.appendingPathComponent(URL(fileURLWithPath: path).lastPathComponent)
                try data.write(to: file, options: .atomic)
                filePreview = DSHFilePreview(url: file, workspacePath: path, text: String(data: data, encoding: .utf8))
            } catch { fileError = error.localizedDescription }
        }
        return .handled
    }
}

private final class DSHFilePreview: Identifiable {
    let id = UUID()
    let url: URL
    let workspacePath: String
    let text: String?
    init(url: URL, workspacePath: String, text: String?) { self.url = url; self.workspacePath = workspacePath; self.text = text }
    deinit { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
}

private struct DSHFilePreviewController: UIViewControllerRepresentable {
    let url: URL
    func makeCoordinator() -> Coordinator { Coordinator(url: url) }
    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}
    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem { url as NSURL }
    }
}

private struct DSHMarkdownStream: View {
    let markdown: String
    let model: DSHTurns
    let config: MarkdownRenderConfig
    let directory: String?
    @Environment(\.dshPreparedImages) private var preparedImages
    @State private var sections: [DSHMarkdownSection]
    @State private var initialMarkdown: String?
    @State private var continuation: AsyncStream<String>.Continuation?

    init(markdown: String, model: DSHTurns, config: MarkdownRenderConfig, initial: [DSHMarkdownSection], relativeTo directory: String? = nil) {
        self.markdown = markdown
        self.model = model
        self.config = config
        self.directory = directory
        _sections = State(initialValue: initial)
        _initialMarkdown = State(initialValue: initial.isEmpty ? nil : markdown)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: config.blockSpacing) {
            ForEach(sections.indices, id: \.self) { index in
                switch sections[index] {
                case .prose(let document):
                    SwiftStreamingMarkdown.DocumentView(renderableDocument: document, config: config).clipped()
                case .quote(let document):
                    SwiftStreamingMarkdown.DocumentView(renderableDocument: document, config: config)
                        .foregroundStyle(dshThinkingTextColor)
                        .opacity(0.85)
                        .padding(.leading, 12)
                        .overlay(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 1)
                                .fill(dshThinkingTextColor.opacity(0.6))
                                .frame(width: 2)
                        }
                        .clipped()
                case .math(let latex):
                    DSHDisplayKaTeX(latex: latex)
                        .frame(maxWidth: .infinity, alignment: .center)
                case .image(let document):
                    SwiftStreamingMarkdown.DocumentView(renderableDocument: document, config: config)
                case .workspaceImage(let path, let alt):
                    DSHWorkspaceImage(path: path, alt: alt, remote: model.remote, initialData: preparedImages[path]).id(path)
                }
            }
        }
        .task {
            let updates = AsyncStream<String>.makeStream(bufferingPolicy: .bufferingNewest(1))
            continuation = updates.continuation
            if initialMarkdown != markdown { updates.continuation.yield(markdown) }
            let streamingParser = IncrementalParser()
            for await text in updates.stream {
                let rendered = await DSHMarkdownPreparer.prepare(text, model: model, config: config, streamingParser: streamingParser, relativeTo: directory)
                guard !Task.isCancelled else { return }
                sections = rendered
            }
        }
        .onChange(of: markdown) { _, text in continuation?.yield(text) }
    }
}

private struct DSHDisplayKaTeX: UIViewRepresentable {
    let latex: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeUIView(context: Context) -> DSHScrollableAttachmentView {
        let attachment = DSHScrollableAttachmentView()
        let math = DSHKaTeXMathView()
        math.onSizeChange = { [weak attachment] in attachment?.invalidateIntrinsicContentSize() }
        attachment.contentView = math
        attachment.isAccessibilityElement = true
        return attachment
    }

    func updateUIView(_ view: DSHScrollableAttachmentView, context: Context) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let size = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits).pointSize
        (view.contentView as? DSHKaTeXMathView)?.update(latex: latex, displayMode: true, fontSize: size)
        view.accessibilityLabel = latex
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: DSHScrollableAttachmentView, context: Context) -> CGSize? {
        uiView.maxWidth = proposal.width
        let size = uiView.intrinsicContentSize
        return CGSize(width: min(size.width, proposal.width ?? size.width), height: size.height)
    }
}

private struct DSHRillProse: View {
    let markdown: String
    let model: DSHTurns
    let config: MarkdownRenderConfig
    var animateText = false
    @State private var source = MarkdownSource()

    private var theme: RillTheme {
        var theme = RillTheme.default
        theme.fonts.heading1 = .title.bold()
        theme.fonts.heading2 = .title2.bold()
        theme.fonts.heading3 = .title3.weight(.semibold)
        theme.fonts.heading4 = .headline
        theme.fonts.heading5 = .subheadline
        theme.fonts.heading6 = .footnote
        theme.fonts.code = .system(.body, design: .monospaced)
        theme.fonts.blockquote = .body
        theme.fonts.table = .body
        theme.colors.textPrimary = config.paragraphStyle.textColor
        theme.colors.link = config.paragraphStyle.textColor
        theme.colors.codeBackground = Color(uiColor: .tertiarySystemFill)
        theme.colors.tableBorder = Color(uiColor: .separator)
        theme.metrics.paragraphSpacing = config.blockSpacing
        return theme
    }

    var body: some View {
        StreamingMarkdownView(
            source,
            theme: theme,
            config: .init(
                animatesAppearance: animateText,
                appendAnimation: animateText ? .fade : .none,
                imageLoader: DSHRillImageLoader(model: model)
            )
        )
        .textSelection(.enabled)
        .onChange(of: markdown, initial: true) { _, text in source.setSnapshot(text) }
    }
}

private struct DSHRillImageLoader: ImageLoading {
    let model: DSHTurns

    func image(for url: URL) async throws -> SwiftUI.Image {
        let data: Data
        if let path = await model.workspaceImagePath(url.relativeString) {
            data = try await model.remote.workspaceImage(path: path)
        } else {
            let (downloaded, _) = try await URLSession.shared.data(from: url)
            data = downloaded
        }
        guard let image = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
        return SwiftUI.Image(uiImage: image)
    }
}

private struct DSHSelectableMath: UIViewRepresentable {
    let latex: String
    let config: MarkdownRenderConfig
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeUIView(context: Context) -> EquationTextView {
        let view = EquationTextView()
        view.backgroundColor = .clear
        view.isEditable = false
        view.isScrollEnabled = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        return view
    }

    func updateUIView(_ view: EquationTextView, context: Context) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        let color = UIColor(config.paragraphStyle.textColor).resolvedColor(with: view.traitCollection)
        guard view.source != latex || view.font != font || view.textColor != color else { return }
        view.source = latex
        view.font = font
        view.textColor = color
        view.accessibilityLabel = latex

        let stack = UIStackView()
        stack.alignment = .center
        for fragment in Self.fragments(latex) {
            let label = MTMathUILabel()
            label.latex = fragment.source
            label.fontSize = font.pointSize
            label.textColor = color
            guard label.error == nil else {
                view.text = latex
                return
            }
            if fragment.boxed {
                label.contentInsets = UIEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
                label.layer.borderWidth = 1 / view.traitCollection.displayScale
                label.layer.borderColor = color.cgColor
            }
            stack.addArrangedSubview(label)
        }
        let fit = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        guard fit.width > 0, fit.height > 0 else {
            view.text = latex
            return
        }
        let size = CGSize(width: ceil(fit.width), height: ceil(fit.height) + 1)
        stack.frame.size = size
        stack.layoutIfNeeded()
        let attachment = NSTextAttachment()
        attachment.image = UIGraphicsImageRenderer(size: size).image { stack.layer.render(in: $0.cgContext) }
        view.attributedText = NSAttributedString(attachment: attachment)
        view.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: EquationTextView, context: Context) -> CGSize? {
        uiView.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
    }

    final class EquationTextView: UITextView {
        var source = ""

        override func copy(_ sender: Any?) {
            UIPasteboard.general.string = source
        }
    }

    private static func fragments(_ latex: String) -> [(source: String, boxed: Bool)] {
        var result: [(String, Bool)] = []
        var start = latex.startIndex
        while let box = latex.range(of: #"\boxed{"#, range: start..<latex.endIndex) {
            var depth = 1
            var escaped = false
            var end = box.upperBound
            while end < latex.endIndex {
                let character = latex[end]
                if !escaped {
                    if character == "{" { depth += 1 }
                    if character == "}" { depth -= 1 }
                    if depth == 0 { break }
                }
                escaped = !escaped && character == "\\"
                end = latex.index(after: end)
            }
            guard depth == 0 else { break }
            if start < box.lowerBound { result.append((String(latex[start..<box.lowerBound]), false)) }
            result.append((String(latex[box.upperBound..<end]), true))
            start = latex.index(after: end)
        }
        if start < latex.endIndex { result.append((String(latex[start...]), false)) }
        return result
    }
}

private struct DSHWorkspaceImage: View {
    let path: String
    let alt: String
    let remote: DSHRemote
    @State private var image: UIImage?
    @State private var imageData: Data?

    init(path: String, alt: String, remote: DSHRemote, initialData: Data?) {
        self.path = path
        self.alt = alt
        self.remote = remote
        _image = State(initialValue: initialData.flatMap(UIImage.init(data:)))
        _imageData = State(initialValue: initialData)
    }

    var body: some View {
        Group {
            if let image {
                DSHPhotoImage(image: image, data: imageData, label: alt.isEmpty ? "Image" : alt)
            } else {
                Label(alt.isEmpty ? "Image" : alt, systemImage: "photo").foregroundStyle(.secondary)
            }
        }
        .task {
            guard image == nil, let data = try? await remote.workspaceImage(path: path), !Task.isCancelled else { return }
            image = UIImage(data: data)
            imageData = data
        }
    }
}

private final class DSHPreviewFile {
    let url: URL
    init(_ url: URL) { self.url = url }
    deinit { try? FileManager.default.removeItem(at: url) }
}

private struct DSHPhotoImage: View {
    let image: UIImage
    let data: Data?
    let label: String
    @State private var presented = false
    @State private var preparedFile: DSHPreviewFile?
    @Namespace private var imageTransition

    var body: some View {
        Button { presented = true } label: {
            SwiftUI.Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .matchedTransitionSource(id: "image", in: imageTransition)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: label))
        .task {
            guard let data, preparedFile == nil else { return }
            let url = await QuickLookImageView.prepare(data: data)
            if Task.isCancelled { if let url { try? FileManager.default.removeItem(at: url) } }
            else if let url { preparedFile = DSHPreviewFile(url) }
        }
        .fullScreenCover(isPresented: $presented) {
            NavigationStack {
                ZStack {
                    Color.black.ignoresSafeArea()
                    QuickLookImageView(image: image, data: data, preparedURL: preparedFile?.url)
                        .ignoresSafeArea()
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { presented = false } label: { SwiftUI.Image(systemName: "xmark") }
                            .accessibilityLabel("Close")
                    }
                }
                .toolbarBackground(.hidden, for: .navigationBar)
                .preferredColorScheme(.dark)
            }
            .navigationTransition(.zoom(sourceID: "image", in: imageTransition))
        }
    }
}

struct DSHShimmer: ViewModifier {
    static let startDelay = 0.6
    static let sweepDuration = 1.0
    static let repeatInterval = 3.0
    static let sweepSteps = 48
    static let sweepStart = -0.5
    static let sweepTravel = 1.75
    static let stops = [0.0, 0.2, 0.3, 0.5]
    static let baseOpacity = 0.7 * 0.55
    static let highlightOpacity = 191.0 / 255

    static func leading(at step: Int) -> Double {
        sweepStart + sweepTravel * Double(step) / Double(sweepSteps)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appearedAt = Date.now

    func body(content: Content) -> some View {
        content.foregroundStyle(Color.primary.opacity(Self.baseOpacity)).overlay {
            if !reduceMotion {
                TimelineView(.animation) { context in
                    let elapsed = context.date.timeIntervalSince(appearedAt) - Self.startDelay
                    let phase = elapsed.truncatingRemainder(dividingBy: Self.repeatInterval)
                    if elapsed >= 0, phase < Self.sweepDuration {
                        let leading = Self.leading(at: Int(phase / Self.sweepDuration * Double(Self.sweepSteps)))
                        LinearGradient(stops: [
                            .init(color: .clear, location: Self.stops[0]),
                            .init(color: .white.opacity(Self.highlightOpacity), location: Self.stops[1]),
                            .init(color: .white.opacity(Self.highlightOpacity), location: Self.stops[2]),
                            .init(color: .clear, location: Self.stops[3])
                        ], startPoint: UnitPoint(x: leading, y: 0), endPoint: UnitPoint(x: leading + 1, y: 0))
                    }
                }
                    .mask { content }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear { appearedAt = .now }
    }
}
