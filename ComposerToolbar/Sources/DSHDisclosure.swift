import SwiftUI

let dshThinkingTextColor = Color(uiColor: UIColor(white: 122.0 / 255, alpha: 1))

struct DSHPinnedDisclosureHeader: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

struct DSHDisclosureContent<Content: View>: View {
    let expanded: Bool
    let content: Content
    var drawsViewportRule = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dshTransitionCoordinator) private var transitionCoordinator
    @State private var mounted = false
    @State private var fraction: CGFloat = 0

    var body: some View {
        RevealLayout(fraction: fraction) {
            if expanded || mounted {
                content
            }
        }
        .overlay(alignment: .topLeading) {
            if drawsViewportRule {
                GeometryReader { geometry in
                    Rectangle().fill(dshThinkingTextColor.opacity(0.7))
                        .frame(width: 1, height: max(0, geometry.size.height - 8))
                        .offset(y: min(8, geometry.size.height))
                }
                .allowsHitTesting(false)
            }
        }
        .clipped()
        .allowsHitTesting(expanded)
        .accessibilityHidden(!expanded)
        .onChange(of: expanded, initial: true) { _, isExpanded in
            let animation = DSHMotion.disclosure(reduceMotion: reduceMotion)
            if isExpanded {
                let token = transitionCoordinator?.begin()
                mounted = true
                DispatchQueue.main.async {
                    guard expanded else {
                        if let token { transitionCoordinator?.end(token) }
                        return
                    }
                    withAnimation(animation, completionCriteria: .removed) {
                        fraction = 1
                    } completion: {
                        if let token { transitionCoordinator?.end(token) }
                    }
                }
            } else if mounted {
                let token = transitionCoordinator?.begin()
                withAnimation(animation, completionCriteria: .removed) {
                    fraction = 0
                } completion: {
                    if fraction == 0 { mounted = false }
                    if let token { transitionCoordinator?.end(token) }
                }
            }
        }
    }

    private struct RevealLayout: Layout {
        var fraction: CGFloat

        var animatableData: CGFloat {
            get { fraction }
            set { fraction = newValue }
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let content = subviews.first else { return CGSize(width: proposal.width ?? 0, height: 0) }
            let size = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
            return CGSize(width: proposal.width ?? size.width, height: (size.height + 8) * min(1, max(0, fraction)))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.minY + 8), proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

struct DSHBoundedScrollBox<Content: View>: View {
    let maxHeight: CGFloat
    var coordinateSpaceName: String? = nil
    var suppressesBottomFadeWhenFollowing = false
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scroll = DSHScrollController(jumpThreshold: 1, followThreshold: 40, requiresScrollIntentForJump: false)
    @State private var hasPinnedHeader = false

    var body: some View {
        ScrollView {
            content()
        }
        .dshManagedScroll(scroll)
        .onAppear { scroll.scrollToBottom() }
        .coordinateSpace(name: coordinateSpaceName ?? "dsh-bounded-scroll")
        .onPreferenceChange(DSHPinnedDisclosureHeader.self) { hasPinnedHeader = $0 }
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .mask {
            GeometryReader { geometry in
                let edgeHeight = max(12, geometry.size.height * 0.06)
                VStack(spacing: 0) {
                    edgeFade(active: scroll.hasContentAbove && !hasPinnedHeader, edge: .top)
                        .frame(height: edgeHeight)
                    Color.black
                    edgeFade(active: scroll.hasContentBelow && !(suppressesBottomFadeWhenFollowing && scroll.followsTail), edge: .bottom)
                        .frame(height: edgeHeight)
                }
            }
        }
    }

    private func edgeFade(active: Bool, edge: UnitPoint) -> some View {
        LinearGradient(colors: [.clear, .black], startPoint: edge,
                       endPoint: edge == .top ? .bottom : .top)
            .overlay {
                Color.black.opacity(active ? 0 : 1)
                    .animation(DSHMotion.edgeFade(reduceMotion: reduceMotion), value: active)
            }
    }
}

struct DSHTimelineDisclosureStyle: DisclosureGroupStyle {
    var fadesContentBelow = false
    var timelineSpace: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: configuration.isExpanded ? [.sectionHeaders] : []) {
            Section {
                DSHDisclosureContent(
                    expanded: configuration.isExpanded,
                    content: configuration.content.frame(maxWidth: .infinity, alignment: .leading),
                    drawsViewportRule: timelineSpace == nil
                )
            } header: {
                Button {
                    let transaction = Transaction(animation: DSHMotion.disclosure(reduceMotion: reduceMotion))
                    withTransaction(transaction) {
                        configuration.isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        configuration.label
                        SwiftUI.Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(dshThinkingTextColor)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
                .background(Color(uiColor: .systemBackground))
                .background {
                    if let timelineSpace, configuration.isExpanded {
                        GeometryReader { geometry in
                            let frame = geometry.frame(in: .named(timelineSpace))
                            Color.clear.preference(
                                key: DSHPinnedDisclosureHeader.self,
                                value: frame.minY <= 1 && frame.maxY > 0
                            )
                        }
                    }
                }
                .overlay(alignment: .bottom) {
                    if configuration.isExpanded && fadesContentBelow {
                        LinearGradient(
                            colors: [Color(uiColor: .systemBackground), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 16)
                        .offset(y: 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(dshThinkingTextColor)
    }
}
