import UIKit
import QuartzCore

@objc(CKTranscriptCollectionView)
final class CKTranscriptCollectionView: UICollectionView {
    private let sendScrollKey = "transcriptSendScroll"
    private var sendScroll: (start: CFTimeInterval, displacement: CGFloat, velocity: CGFloat,
                             frequency: CGFloat, duration: CFTimeInterval, clock: Double)?

    func animateSendOffset(to target: CGFloat) {
        let now = layer.convertTime(CACurrentMediaTime(), from: nil)
        let current = layer.presentation()?.bounds.minY ?? contentOffset.y
        var velocity: CGFloat = 0
        if let previous = sendScroll, layer.animation(forKey: sendScrollKey) != nil {
            // The presentation layer supplies the position. The running spring supplies the velocity.
            let t = max(0, min(previous.duration, (now - previous.start) / previous.clock))
            let slope = previous.velocity + previous.frequency * previous.displacement
            let decay = exp(-previous.frequency * t)
            velocity = (previous.velocity - previous.frequency * slope * t) * decay
        }

        let spring = CASpringAnimation(perceptualDuration: 0.3, bounce: 0)
        let frequency = sqrt(spring.stiffness / spring.mass)
        let displacement = current - target
        let duration = spring.settlingDuration
        let clock = Double(animationDragCoefficient())
        let slope = velocity + frequency * displacement
        let animation = CAKeyframeAnimation(keyPath: "bounds.origin.y")
        animation.isAdditive = true
        // Starting at commit keeps time spent preparing the send out of the new spring.
        animation.duration = duration * clock
        let steps = max(1, Int(ceil(duration * 120)))
        animation.values = (0...steps).map { step -> CGFloat in
            if step == steps { return 0 }
            let t = duration * Double(step) / Double(steps)
            return (displacement + slope * t) * exp(-frequency * t)
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contentOffset.y = target
        layer.add(animation, forKey: sendScrollKey)
        CATransaction.commit()
        sendScroll = (now, displacement, velocity, frequency, duration, clock)
    }

    func stopSendScroll() {
        defer { sendScroll = nil }
        guard layer.animation(forKey: sendScrollKey) != nil else { return }
        let visibleY = layer.presentation()?.bounds.minY ?? contentOffset.y
        let layout = collectionViewLayout as? CKTranscriptCompositionalLayout
        let wasApplyingSendOffset = layout?.isApplyingSendOffset ?? false
        layout?.isApplyingSendOffset = true
        defer { layout?.isApplyingSendOffset = wasApplyingSendOffset }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contentOffset.y = visibleY
        layer.removeAnimation(forKey: sendScrollKey)
        CATransaction.commit()
    }
}

@objc(CKTranscriptCompositionalLayout)
final class CKTranscriptCompositionalLayout: UICollectionViewCompositionalLayout {
    private var offsets: [IndexPath: CGFloat] = [:]
    private var easing: [IndexPath: Double] = [:]
    private var targetEasing: [IndexPath: Double] = [:]
    private var anchorY: CGFloat?
    private var resistance: CGFloat = 0
    private var easingUp = false
    private var displayLink: CADisplayLink?
    private var previousTimestamp: CFTimeInterval?
    private var runningTime: CFTimeInterval = 0
    private var frameDuration: CFTimeInterval?
    var isOutgoing: ((IndexPath) -> Bool)?
    var isApplyingSendOffset = false
    private let traceFrames = ProcessInfo.processInfo.arguments.contains("--trace-scroll-dynamics")
    private var trace: FileHandle?

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        if let collectionView, collectionView.window != nil,
           UIApplication.shared.applicationState != .background, !UIAccessibility.isReduceMotionEnabled,
           !isApplyingSendOffset,
           collectionView.numberOfItems(inSection: 0) > 0,
           collectionView.isTracking || collectionView.isDecelerating {
            let delta = newBounds.minY - collectionView.bounds.minY
            if delta != 0 {
                resistance += delta
                runningTime = 0
                if displayLink == nil {
                    let link = CADisplayLink(target: self, selector: #selector(step(_:)))
                    displayLink = link
                    link.add(to: .main, forMode: .common)
                }
            }
        }
        return super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }

    @objc private func step(_ link: CADisplayLink) {
        guard collectionView?.window != nil, UIApplication.shared.applicationState != .background,
              !UIAccessibility.isReduceMotionEnabled else {
            resetDynamics()
            return
        }
        let duration = previousTimestamp.map { link.timestamp - $0 } ?? 0
        previousTimestamp = link.timestamp
        if duration > 0 && duration <= 2 { runningTime += duration }
        frameDuration = duration
        invalidateLayout(with: _invalidationContextForRefreshingVisibleElementAttributes())
    }

    override func prepare() {
        super.prepare()
        guard let collectionView, let frameDuration else { return }
        self.frameDuration = nil
        let delta = resistance
        if delta != 0 { easingUp = delta > 0 }
        let scale = collectionView.window?.screen.scale ?? collectionView.traitCollection.displayScale
        let pixelScale = scale > 0 ? scale : 1
        let restThreshold = 0.25 / pixelScale
        let epsilon = CGFloat(Float.ulpOfOne)
        let spacing = (UIFont.preferredFont(forTextStyle: .body, compatibleWith: collectionView.traitCollection)
            ._scaledValue(forValue: 4) * pixelScale).rounded() / pixelScale
        let ratio = frameDuration / Double(Float(1.0 / 60.0))
        let count = collectionView.numberOfItems(inSection: 0)
        var previous: (target: CGRect, current: CGRect)?
        var resting = true
        let bounds = collectionView.bounds
        let time = CACurrentMediaTime()
        let state = collectionView.isTracking ? "drag" : collectionView.isDecelerating ? "decelerate" : "idle"
        var frameRows = ""
        for index in 0..<count {
            let item = easingUp ? count - 1 - index : index
            let path = IndexPath(item: item, section: 0)
            guard let attributes = super.layoutAttributesForItem(at: path) else { continue }
            let target = attributes.frame
            let coefficient = easing[path] ?? initialEasing(at: path)
            let remaining = 1 - coefficient
            let fraction = remaining < 1
                ? min(1, remaining * (1 - pow(remaining, ratio)) / (1 - remaining))
                : 1
            var y = target.minY + ((offsets[path] ?? 0) + resistance) * (1 - fraction)
            if abs(y - target.minY) < restThreshold {
                y = target.minY
            } else {
                resting = false
            }

            if let previous {
                if easingUp {
                    let gap = target.minY - (previous.target.minY - spacing - target.height)
                    y = min(y, gap > epsilon ? previous.current.minY : previous.current.minY - spacing - target.height)
                } else {
                    let gap = spacing + previous.target.maxY - target.minY
                    y = max(y, gap <= epsilon ? spacing + previous.current.maxY : previous.current.minY)
                }
            }
            if abs(delta) > 2.5 { y = (y * pixelScale).rounded() / pixelScale }
            let current = target.offsetBy(dx: 0, dy: y - target.minY)
            previous = (target, current)
            offsets[path] = current.minY == target.minY ? nil : current.minY - target.minY
            if abs(delta) > 2 {
                easing[path] = targetEasing[path]
            }
            if traceFrames, target.intersects(bounds) || current.intersects(bounds) {
                let nextEasing = easing[path] ?? initialEasing(at: path)
                frameRows += "\(time),\(state),\(bounds.minY),\(item),\(target.minY),\(current.minY),\(current.height),\(nextEasing),\(frameDuration),\(delta),\(coefficient)\n"
            }
        }
        if !frameRows.isEmpty { recordFrame(frameRows) }
        resistance = 0
        if resting || runningTime > 10 { stopDisplayLink() }
    }

    private func initialEasing(at path: IndexPath) -> Double {
        Double(Float(0.9)) + orientationEasing(at: path)
    }

    private func orientationEasing(at path: IndexPath) -> Double {
        isOutgoing?(path) == true ? 0 : Double(Float(0.01))
    }

    func setScrollAnchor(_ anchor: CGFloat) {
        guard anchorY != anchor else { return }
        anchorY = anchor
        updateTargetEasing(anchor: anchor)
    }

    func setScrollDestination(_ destination: CGFloat) {
        guard let anchorY else { return }
        updateTargetEasing(anchor: anchorY, destination: destination)
    }

    private func updateTargetEasing(anchor: CGFloat, destination: CGFloat? = nil) {
        guard let collectionView, !UIAccessibility.isReduceMotionEnabled else { return }
        let height = collectionView.bounds.height
        guard height > 0 else { return }
        for item in 0..<collectionView.numberOfItems(inSection: 0) {
            let path = IndexPath(item: item, section: 0)
            guard let frame = layoutAttributesForItem(at: path)?.frame else { continue }
            let distance = abs(frame.midY - anchor)
            let orientation = orientationEasing(at: path)
            var start = orientation
            var end = orientation + 0.75
            var control = end
            var range = height
            var inset: CGFloat = 0
            if let destination {
                guard distance > height else { continue }
                range = max(height / 2, destination >= anchor ? destination - anchor : anchor - height - destination)
                inset = height
                start = end
                control = start
                end = orientation + Double(Float(0.9))
            }
            let samples = [-frame.height / 2, 0, frame.height / 2]
            targetEasing[path] = samples.reduce(0.0) { value, sample in
                let t = min(1, max(0, (distance + sample - inset) / range))
                return value + t * t * 3 * (start - 2 * control + control)
                    + pow(t, 3) * (end - start) + t * 3 * (control - start) + start
            } / Double(samples.count)
        }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        super.layoutAttributesForItem(at: indexPath).map(applyingDynamics)
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        let overscan = offsets.values.reduce(CGFloat.zero) { max($0, abs($1)) }
        return super.layoutAttributesForElements(in: rect.insetBy(dx: 0, dy: -overscan))?.map(applyingDynamics)
    }

    private func applyingDynamics(_ attributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        guard attributes.representedElementCategory == .cell, let offset = offsets[attributes.indexPath] else {
            return attributes
        }
        let copy = attributes.copy() as! UICollectionViewLayoutAttributes
        copy.frame = attributes.frame.offsetBy(dx: 0, dy: offset)
        return copy
    }

    func resetDynamics() {
        let hadOffsets = !offsets.isEmpty
        stopDisplayLink()
        offsets.removeAll()
        easing.removeAll()
        targetEasing.removeAll()
        anchorY = nil
        resistance = 0
        if hadOffsets {
            invalidateLayout(with: _invalidationContextForRefreshingVisibleElementAttributes())
        }
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
        previousTimestamp = nil
        runningTime = 0
    }

    private func recordFrame(_ rows: String) {
        if trace == nil {
            let url = URL.documentsDirectory.appending(path: "standalone-scroll.csv")
            let header = Data("time,state,offset,item,target,current,height,easing,frameDuration,resistance,appliedEasing\n".utf8)
            try? header.write(to: url)
            trace = try? FileHandle(forWritingTo: url)
            trace?.seekToEndOfFile()
        }
        trace?.write(Data(rows.utf8))
    }
}

@objc(CKTranscriptCollectionViewController)
final class CKTranscriptCollectionViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private let showsIncomingFixture = ProcessInfo.processInfo.arguments.contains("--incoming-bubble-fixture")
    private let showsOutgoingFixture = ProcessInfo.processInfo.arguments.contains("--outgoing-bubble-fixture")
    private let showsContextFixture = ProcessInfo.processInfo.arguments.contains("--fixture-context-message")
    private var messages: [ConversationMessage] = []
    private var scrollToLatest = false
    weak var entryView: CKMessageEntryView?
    private var pendingSendSource: CGRect?
    private let insetTraceURL: URL? = ProcessInfo.processInfo.arguments.contains("--inset-trace")
        ? URL.documentsDirectory.appending(path: "inset-trace.txt") : nil

    override func loadView() {
        let layout = CKTranscriptCompositionalLayout { [showsIncomingFixture, showsOutgoingFixture] _, _ in
            let isFixture = showsIncomingFixture || showsOutgoingFixture
            let height = CKTranscriptBalloonCell.fixtureHeight
            let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1),
                                              heightDimension: isFixture ? .absolute(height) : .estimated(height))
            let item = NSCollectionLayoutItem(layoutSize: size)
            let group = NSCollectionLayoutGroup.vertical(layoutSize: size, subitems: [item])
            let section = NSCollectionLayoutSection(group: group)
            if isFixture {
                section.contentInsets.top = showsOutgoingFixture ? 323 : 277 + 2.0 / 3
            }
            return section
        }
        layout.isOutgoing = { [weak self] path in
            guard let self, messages.indices.contains(path.item) else { return false }
            return messages[path.item].sender == .local
        }
        let collection = CKTranscriptCollectionView(frame: .zero, collectionViewLayout: layout)
        collection.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collection.backgroundColor = .systemBackground
        collection.isPrefetchingEnabled = false
        collection.keyboardDismissMode = .interactive
        collection.contentInsetAdjustmentBehavior = .never
        collection.updateInsetBottomDuringKeyboardDismiss = true
        collection.alwaysBounceVertical = true
        collection.showsHorizontalScrollIndicator = false
        collection.automaticallyAdjustsScrollIndicatorInsets = false
        collection.register(CKTranscriptBalloonCell.self, forCellWithReuseIdentifier: "CKTranscriptBalloonCell")
        collection.dataSource = self
        collection.delegate = self
        view = collection
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        (scrollView as? CKTranscriptCollectionView)?.stopSendScroll()
        let layout = (scrollView as? UICollectionView)?.collectionViewLayout as? CKTranscriptCompositionalLayout
        layout?.setScrollAnchor(scrollView.panGestureRecognizer.location(in: scrollView).y)
    }

    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint,
                                   targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        targetContentOffset.pointee.x = 0
        let layout = (scrollView as? UICollectionView)?.collectionViewLayout as? CKTranscriptCompositionalLayout
        layout?.setScrollDestination(targetContentOffset.pointee.y)
    }

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        1
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        showsIncomingFixture || showsOutgoingFixture ? 1 : messages.count
    }

    func showMessages(_ messages: [ConversationMessage], sendSource: CGRect? = nil) {
        guard !showsIncomingFixture, !showsOutgoingFixture else { return }
        let previousCount = self.messages.count
        let append = previousCount > 0 && messages.count == previousCount + 1
            && messages.dropLast().elementsEqual(self.messages)
        guard let collection = view as? UICollectionView else { return }
        self.messages = messages
        scrollToLatest = !messages.isEmpty && (!showsContextFixture || sendSource != nil)
        pendingSendSource = sendSource
        if append {
            let previous = IndexPath(item: previousCount - 1, section: 0)
            (collection.cellForItem(at: previous) as? CKTranscriptBalloonCell)?
                .setHasTail(hasTail(at: previous.item), animated: true)
            let inserted = IndexPath(item: previousCount, section: 0)
            if sendSource != nil {
                traceSendOffset("before insert", in: collection)
                // The flight and viewport spring already animate this insertion.
                UIView.performWithoutAnimation { collection.insertItems(at: [inserted]) }
                traceSendOffset("after insert", in: collection)
            } else {
                collection.insertItems(at: [inserted])
            }
        } else {
            (collection.collectionViewLayout as? CKTranscriptCompositionalLayout)?.resetDynamics()
            collection.reloadData()
        }
    }

    private func hasTail(at index: Int) -> Bool {
        index + 1 == messages.count || !messages[index].isContiguous(with: messages[index + 1])
    }

    func updateInsets(top: CGFloat, bottom: CGFloat) {
        guard !showsIncomingFixture, !showsOutgoingFixture, let collection = view as? CKTranscriptCollectionView else { return }
        let insets = UIEdgeInsets(top: top, left: 0, bottom: bottom, right: 0)
        if collection.contentInset != insets {
            let previous = collection.adjustedContentInset
            let previousBottom = max(-previous.top, collection.contentSize.height - collection.bounds.height + previous.bottom)
            let followsBottom = collection.contentOffset.y >= previousBottom - 1 / max(1, collection.traitCollection.displayScale)
            collection.contentInset = insets
            collection.verticalScrollIndicatorInsets = insets
            if !scrollToLatest && followsBottom && !collection.isTracking && !collection.isDecelerating {
                let latest = max(-top, collection.contentSize.height - collection.bounds.height + bottom)
                collection.contentOffset.y = latest
            }
        }
        if scrollToLatest {
            scrollToLatest = false
            if pendingSendSource != nil {
                traceSendOffset("before initial layout", in: collection)
            }
            collection.layoutIfNeeded()
            let latest = IndexPath(item: messages.count - 1, section: 0)
            if let source = pendingSendSource {
                pendingSendSource = nil
                traceSendOffset("after initial layout", in: collection)
                let target = max(-top, collection.contentSize.height - collection.bounds.height + bottom)
                if collection.contentOffset.y != target {
                    let layout = collection.collectionViewLayout as? CKTranscriptCompositionalLayout
                    layout?.isApplyingSendOffset = true
                    defer { layout?.isApplyingSendOffset = false }
                    collection.animateSendOffset(to: target)
                }
                if let entryView {
                    var cell = collection.cellForItem(at: latest) as? CKTranscriptBalloonCell
                    if cell == nil {
                        collection.layoutIfNeeded()
                        cell = collection.cellForItem(at: latest) as? CKTranscriptBalloonCell
                        traceSendOffset("after send layout", in: collection)
                    }
                    cell?.animateSend(from: source, behind: entryView)
                }
            } else {
                collection.stopSendScroll()
                collection.scrollToItem(at: latest, at: .bottom, animated: false)
                collection.layoutIfNeeded()
            }
        }
        if let insetTraceURL {
            let now = CACurrentMediaTime()
            let latest = messages.isEmpty ? "nil" : String(messages.count - 1)
            var lastFrame = "nil"
            if !messages.isEmpty {
                let path = IndexPath(item: messages.count - 1, section: 0)
                if let cell = collection.cellForItem(at: path) {
                    let frame = cell.convert(cell.bounds, to: nil)
                    lastFrame = "(\(frame.origin.x), \(frame.origin.y), \(frame.width), \(frame.height))"
                }
            }
            let off = "(\(collection.contentOffset.x), \(collection.contentOffset.y))"
            let bounds = "(\(collection.bounds.origin.x), \(collection.bounds.origin.y), \(collection.bounds.width), \(collection.bounds.height))"
            let line = String(format: "%.4f inset top=%.3f bottom=%.3f off=%@ bounds=%@ items=%ld latest=%@ last=%@\n",
                              now, insets.top, insets.bottom, off, bounds, messages.count, latest, lastFrame)
            if !FileManager.default.fileExists(atPath: insetTraceURL.path) {
                try? FileManager.default.createDirectory(at: insetTraceURL.deletingLastPathComponent(),
                                                         withIntermediateDirectories: true)
                try? line.write(to: insetTraceURL, atomically: true, encoding: .utf8)
            } else if let handle = try? FileHandle(forWritingTo: insetTraceURL) {
                handle.seekToEndOfFile()
                handle.write(line.data(using: .utf8)!)
                try? handle.close()
            }
        }
    }

    private func traceSendOffset(_ phase: String, in collection: UICollectionView) {
        guard let insetTraceURL, let file = try? FileHandle(forWritingTo: insetTraceURL) else { return }
        let visibleY = collection.layer.presentation()?.bounds.minY ?? collection.contentOffset.y
        let line = "\(CACurrentMediaTime()) send \(phase) modelY=\(collection.contentOffset.y) visibleY=\(visibleY) bottom=\(collection.adjustedContentInset.bottom) height=\(collection.contentSize.height)\n"
        defer { try? file.close() }
        _ = try? file.seekToEnd()
        try? file.write(contentsOf: Data(line.utf8))
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CKTranscriptBalloonCell", for: indexPath) as! CKTranscriptBalloonCell
        if showsIncomingFixture || showsOutgoingFixture {
            cell.configure(outgoing: showsOutgoingFixture,
                           text: showsOutgoingFixture ? "Trace probe reply" : "Trace probe bubble", isFixture: true)
        } else {
            let message = messages[indexPath.item]
            cell.configure(outgoing: message.sender == .local, text: message.text,
                           isFixture: false, hasTail: hasTail(at: indexPath.item))
        }
        return cell
    }
}
