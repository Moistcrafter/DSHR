import SwiftUI

enum DSHMotion {
    static func disclosure(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(duration: 0.28, bounce: 0)
    }

    static func sendSpring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .interpolatingSpring(mass: 1, stiffness: 141.75909, damping: 17.35028)
    }

    static func edgeFade(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(duration: 0.22, bounce: 0)
    }

    static func jump(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .default
    }
}

@MainActor
@Observable
final class DSHTransitionCoordinator {
    private(set) var activeIDs: Set<UUID> = []
    var isActive: Bool { !activeIDs.isEmpty }
    var onAllSettled: (() -> Void)?

    func begin() -> UUID {
        let id = UUID()
        activeIDs.insert(id)
        return id
    }

    func end(_ id: UUID) {
        guard activeIDs.remove(id) != nil else { return }
        if activeIDs.isEmpty {
            onAllSettled?()
        }
    }
}

private struct DSHTransitionCoordinatorKey: EnvironmentKey {
    static let defaultValue: DSHTransitionCoordinator? = nil
}

extension EnvironmentValues {
    var dshTransitionCoordinator: DSHTransitionCoordinator? {
        get { self[DSHTransitionCoordinatorKey.self] }
        set { self[DSHTransitionCoordinatorKey.self] = newValue }
    }
}

struct DSHScrollMetrics: Equatable {
    let contentHeight: CGFloat
    let containerHeight: CGFloat
    let contentOffsetY: CGFloat
    let visibleMaxY: CGFloat
    let topInset: CGFloat
    let bottomInset: CGFloat

    static let zero = DSHScrollMetrics(
        contentHeight: 0,
        containerHeight: 0,
        contentOffsetY: 0,
        visibleMaxY: 0,
        topInset: 0,
        bottomInset: 0
    )

    var normalizedOffsetY: CGFloat {
        contentOffsetY + topInset
    }

    var maximumOffsetY: CGFloat {
        max(-topInset, contentHeight + bottomInset - containerHeight)
    }

    var maximumNormalizedOffsetY: CGFloat {
        maximumOffsetY + topInset
    }

    var distanceFromBottom: CGFloat {
        max(0, contentHeight - visibleMaxY)
    }

    var pastBottom: CGFloat {
        contentOffsetY - maximumOffsetY
    }

    var hasContentAbove: Bool {
        normalizedOffsetY > 1
    }
}

@MainActor
@Observable
final class DSHScrollController {
    @ObservationIgnored var position = ScrollPosition() {
        didSet { onPositionChange?(position) }
    }
    @ObservationIgnored var onPositionChange: ((ScrollPosition) -> Void)?
    private(set) var followsTail = true
    private(set) var userScrolling = false
    private(set) var hasUserScrolled = false
    private(set) var showsJumpButton = false
    private(set) var hasContentAbove = false
    private(set) var hasContentBelow = false
    private(set) var isPastBottom = false
    private(set) var viewportHeight: CGFloat = 0
    @ObservationIgnored private(set) var metrics: DSHScrollMetrics = .zero

    let transitions = DSHTransitionCoordinator()

    private let jumpThreshold: CGFloat
    private let followThreshold: CGFloat
    private let requiresScrollIntentForJump: Bool
    private var isPrepending = false
    private var prependReady = false
    private var prependAnchorOffsetY: CGFloat?
    private var suppressInstantFollowUntil: Date = .distantPast

    var onNearTop: ((_ previousOffsetY: CGFloat, _ currentOffsetY: CGFloat) -> Void)?

    init(
        jumpThreshold: CGFloat = 32,
        followThreshold: CGFloat = 50,
        requiresScrollIntentForJump: Bool = true
    ) {
        self.jumpThreshold = jumpThreshold
        self.followThreshold = followThreshold
        self.requiresScrollIntentForJump = requiresScrollIntentForJump
        self.transitions.onAllSettled = { [weak self] in
            self?.clampIfNeeded()
        }
    }

    func scrollToBottom(animation: Animation? = nil) {
        followsTail = true
        showsJumpButton = false
        if let animation {
            suppressInstantFollowUntil = Date().addingTimeInterval(0.45)
            withAnimation(animation) {
                self.position.scrollTo(edge: .bottom)
            }
        } else if metrics.contentHeight > 0 {
            position.scrollTo(y: metrics.maximumNormalizedOffsetY)
        } else {
            position.scrollTo(edge: .bottom)
        }
    }

    func followTailIfActive(animation: Animation? = nil) {
        guard followsTail, !userScrolling, !transitions.isActive else { return }
        let action = {
            if self.metrics.contentHeight > 0 {
                self.position.scrollTo(y: self.metrics.maximumNormalizedOffsetY)
            } else {
                self.position.scrollTo(edge: .bottom)
            }
        }
        if let animation {
            withAnimation(animation, action)
        } else {
            action()
        }
    }

    func beginPrepend() {
        followsTail = false
        isPrepending = true
        prependReady = false
        prependAnchorOffsetY = metrics.normalizedOffsetY
    }

    func commitPrepend() { prependReady = true }

    func endPrepend() {
        isPrepending = false
        prependReady = false
        prependAnchorOffsetY = nil
    }

    func handlePhaseChange(_ phase: ScrollPhase) {
        let active = phase == .interacting || phase == .decelerating
        userScrolling = active
        if phase == .interacting {
            hasUserScrolled = true
            showsJumpButton = hasContentBelow
        }
        if !active {
            clampIfNeeded()
        }
    }

    func handleMetricsChange(from old: DSHScrollMetrics, to new: DSHScrollMetrics) {
        metrics = new
        if viewportHeight != new.containerHeight { viewportHeight = new.containerHeight }
        if hasContentAbove != new.hasContentAbove { hasContentAbove = new.hasContentAbove }
        let below = new.distanceFromBottom > jumpThreshold
        if hasContentBelow != below { hasContentBelow = below }
        let showJump = (requiresScrollIntentForJump ? hasUserScrolled : true) && below
        if showsJumpButton != showJump { showsJumpButton = showJump }
        let pastBottom = new.pastBottom > 1
        if isPastBottom != pastBottom { isPastBottom = pastBottom }

        if userScrolling {
            let follows = new.distanceFromBottom < followThreshold
            if followsTail != follows { followsTail = follows }
        }

        if isPrepending && !prependReady && userScrolling {
            prependAnchorOffsetY = new.normalizedOffsetY
        }

        if isPrepending && prependReady, new.contentHeight > old.contentHeight {
            let delta = new.contentHeight - old.contentHeight
            position.scrollTo(y: old.normalizedOffsetY + delta)
            isPrepending = false
            prependReady = false
            prependAnchorOffsetY = nil
            return
        }

        if !userScrolling && !transitions.isActive && Date() >= suppressInstantFollowUntil {
            if new.pastBottom > 1 && (new.contentHeight < old.contentHeight || old.pastBottom <= 1) {
                position.scrollTo(y: new.maximumNormalizedOffsetY)
            } else if followsTail && (new.contentHeight > old.contentHeight || new.containerHeight != old.containerHeight || (!hasUserScrolled && new.distanceFromBottom > 1)) {
                position.scrollTo(y: new.maximumNormalizedOffsetY)
            }
        }

        if userScrolling {
            onNearTop?(old.normalizedOffsetY, new.normalizedOffsetY)
        }
    }

    func clampIfNeeded() {
        guard !userScrolling, !transitions.isActive, isPastBottom else { return }
        position.scrollTo(y: metrics.maximumNormalizedOffsetY)
    }
}

struct DSHManagedScrollModifier: ViewModifier {
    @Bindable var controller: DSHScrollController
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .scrollPosition($position)
            .onAppear { controller.onPositionChange = { position = $0 } }
            .onDisappear { controller.onPositionChange = nil }
            .onScrollPhaseChange { _, phase in
                controller.handlePhaseChange(phase)
            }
            .onScrollGeometryChange(for: DSHScrollMetrics.self) { geometry in
                DSHScrollMetrics(
                    contentHeight: geometry.contentSize.height,
                    containerHeight: geometry.containerSize.height,
                    contentOffsetY: geometry.contentOffset.y,
                    visibleMaxY: geometry.visibleRect.maxY,
                    topInset: geometry.contentInsets.top,
                    bottomInset: geometry.contentInsets.bottom
                )
            } action: { old, new in
                controller.handleMetricsChange(from: old, to: new)
            }
            .environment(\.dshTransitionCoordinator, controller.transitions)
    }
}

extension View {
    func dshManagedScroll(_ controller: DSHScrollController) -> some View {
        modifier(DSHManagedScrollModifier(controller: controller))
    }
}
