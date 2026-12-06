import UIKit
import Darwin

func animationDragCoefficient() -> CGFloat {
    #if targetEnvironment(simulator)
    if let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "UIAnimationDragCoefficient") {
        let coefficient = unsafeBitCast(symbol, to: (@convention(c) () -> Float).self)
        return max(1, CGFloat(coefficient()))
    }
    #endif
    return 1
}

@objc(CKBalloonTextView)
private final class CKBalloonTextView: UITextView {}

@objc(CKBalloonShapeLayer)
private final class CKBalloonShapeLayer: CAShapeLayer {}

@objc(CKTextBalloonView)
private final class CKTextBalloonView: UIView {
    private static let referenceWidth: CGFloat = 176.66666666666666
    private let textView = CKBalloonTextView(usingTextLayoutManager: true)
    private let shape = CKBalloonShapeLayer()
    private let outgoing: Bool
    private let gradient = CALayer()
    private let gradientTracking = CALayer()
    private let gradientContent = CALayer()
    @objc private(set) var hasTail: Bool
    var messageText: String { textView.text }
    static let textOriginX: CGFloat = 9

    private func makeOutline(width: CGFloat, height: CGFloat, tailProgress: CGFloat? = nil) -> CGPath {
        let rightEdgeDelta = width - Self.referenceWidth
        // shortcut: stretch the straight sides for multiline bubbles until taller outlines are verified.
        let bottomDelta = height - CKTranscriptBalloonCell.fixtureHeight
        let path = CGMutablePath()
        path.move(to: CGPoint(x: width, y: 20.1435546875))
        // Control points recorded in Verification/incoming-bubble-cgpath.txt.
        var segments: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (176.66666666666666, 17.590565310754357, 176.1813576749868, 15.060846121307339, 175.23658251197992, 12.689105273503465),
            (173.18908496811665, 7.5491166807644232, 169.15666603385415, 3.4775816985500012, 163.94613274283853, 1.5089818826171875),
            (159.17386277115884, 0, 154.74060882486978, 0, 145.87391964029948, 0),
            (145.87391964029948, 0, 30.792747026367181, 0, 30.792747026367181, 0),
            (21.926057841796876, 0, 17.492803895507819, 0, 12.720533923828128, 1.5089818826171875),
            (7.5100006328125062, 3.4054693554687496, 3.405469355468739, 7.5491166807644232, 1.4300841546867389, 12.689105273503465),
            (0.48530899167985808, 15.060846121307339, 0, 17.590565310754357, 0, 20.1435546875),
            (0, 20.1435546875, 0, 20.1435546875, 0, 20.1435546875),
            (0, 24.480645922373046, 1.4250557763671736, 28.702734984873047, 4.0568111962890612, 32.1533259028418),
            (5.1232109814453111, 33.551349431689452, 6.3544857617187631, 34.783573779130862, 7.7149814453125032, 35.831941859873048),
            (9.6537985839843827, 37.343715639169922, 10.492777636718756, 38.920955971201174, 10.492777636718756, 40.693588783701173),
            (10.492777636718756, 41.8850800434668, 10.282277490234378, 43.062470814951169, 8.5710825195312452, 45.310491518076169),
            (7.75023266601562, 46.388171693857423, 8.5741040527343841, 47.488009779794922, 9.8572484863281318, 47.000535756357422),
            (12.49605415039062, 45.9983939106543, 15.50147250976562, 44.174395033701174, 18.134235107421887, 42.2275204731543),
            (20.493045361328114, 40.483088637216795, 21.121524267578138, 40.306832533701169, 22.228412597656245, 40.299782289560547),
            (22.228412597656245, 40.299782289560547, 145.87391964029948, 40.287109375, 145.87391964029948, 40.287109375),
            (154.74060882486978, 40.287109375, 159.17386277115884, 40.287109375, 163.94613274283853, 38.778127492382815),
            (169.15666603385415, 36.881640019531247, 173.26119731119792, 32.737992694235579, 175.23658251197992, 27.598004101496535),
            (176.1813576749868, 25.226263253692661, 176.66666666666666, 22.696544064245643, 176.66666666666666, 20.1435546875)
        ]
        let progress = tailProgress ?? (hasTail ? 1 : 0)
        if progress < 1 {
            // The tailless path has the same command count and replaces the lower-left section.
            let tailless: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0, 22.696544064245643, 0.48530899167985808, 25.226263253692661, 1.4300841546867389, 27.598004101496535),
                (2.0890909830729072, 29.312780380249023, 2.9850870768229072, 30.908639907836914, 4.0800577799479072, 32.347171783447266),
                (5.1809488932291572, 33.793472290039062, 6.4829661051432197, 35.080738067626953, 7.9475199381510322, 36.169937133789062),
                (9.3926493326822822, 37.244686126708984, 10.996012369791657, 38.126583099365234, 12.720530192057282, 38.778125762939453),
                (14.623560587565095, 39.379859924316406, 16.472681681315095, 39.741641998291016, 18.570521036783845, 39.959156036376953),
                (20.32726542154947, 40.141307830810547, 22.258433024088532, 40.222286224365234, 24.541712443033845, 40.258289337158203),
                (26.369394938151032, 40.287109375, 28.422693888346345, 40.287109375, 30.792750040690095, 40.287109375),
                (30.792750040690095, 40.287109375, 145.87391964029948, 40.287109375, 145.87391964029948, 40.287109375)
            ]
            func interpolate(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
                start + (end - start) * progress
            }
            for (index, start) in tailless.enumerated() {
                let end = segments[index + 8]
                segments[index + 8] = (
                    interpolate(start.0, end.0), interpolate(start.1, end.1),
                    interpolate(start.2, end.2), interpolate(start.3, end.3),
                    interpolate(start.4, end.4), interpolate(start.5, end.5)
                )
            }
        }
        for (index, (cx1, cy1, cx2, cy2, x, y)) in segments.enumerated() {
            // The long top and bottom segments each join a fixed left point to the moving right edge.
            let firstPointMoves = index < 4 || index >= 16
            let endMoves = index < 3 || index >= 15
            let yOffset = index >= 8 ? bottomDelta : 0
            if index == 8 && bottomDelta > 0 {
                path.addLine(to: CGPoint(x: 0, y: 20.1435546875 + bottomDelta))
            }
            path.addCurve(to: CGPoint(x: x + (endMoves ? rightEdgeDelta : 0), y: y + yOffset),
                          control1: CGPoint(x: cx1 + (firstPointMoves ? rightEdgeDelta : 0), y: cy1 + yOffset),
                          control2: CGPoint(x: cx2 + (endMoves ? rightEdgeDelta : 0), y: cy2 + yOffset))
        }
        path.closeSubpath()
        guard outgoing else { return path }
        var reflection = CGAffineTransform(translationX: width, y: 0).scaledBy(x: -1, y: 1)
        return path.copy(using: &reflection)!
    }

    init(frame: CGRect, outgoing: Bool, text: String, hasTail: Bool) {
        self.outgoing = outgoing
        self.hasTail = hasTail
        super.init(frame: frame)
        if outgoing {
            gradientContent.contents = UIImage(named: "outgoing-gradient-backing")?.cgImage
            gradientContent.anchorPoint = .zero
            gradientTracking.addSublayer(gradientContent)
            gradient.addSublayer(gradientTracking)
            gradient.mask = shape
            layer.addSublayer(gradient)
        } else {
            shape.fillColor = UIColor(red: 0.15058823529411766, green: 0.15058823529411766,
                                      blue: 0.16062745098039216, alpha: 1).cgColor
            layer.addSublayer(shape)
        }

        textView.isEditable = false
        textView.isSelectable = false
        textView.isScrollEnabled = false
        textView.clipsToBounds = false
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
        setMessageText(text)
        addSubview(textView)
    }

    private func setMessageText(_ text: String) {
        textView.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.preferredFont(forTextStyle: UIFont.TextStyle(rawValue: "UICTFontTextStyleShortBody")),
            .foregroundColor: UIColor.white
        ])
    }

    func reuse(text: String, hasTail: Bool) {
        shape.removeAnimation(forKey: "tailTransition")
        setMessageText(text)
        setHasTail(hasTail, animated: false)
        isHidden = false
        setNeedsLayout()
    }

    func setHasTail(_ hasTail: Bool, animated: Bool) {
        guard self.hasTail != hasTail else { return }
        let oldPath = shape.presentation()?.path ?? shape.path
        self.hasTail = hasTail
        guard !bounds.isEmpty else { return }
        let newPath = makeOutline(width: bounds.width, height: bounds.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.path = newPath
        CATransaction.commit()
        if animated, let oldPath {
            if retargetSendOutline(from: oldPath) { return }
            // shortcut: morph the recovered outlines until the native layer transition is reconstructed.
            let change = CABasicAnimation(keyPath: "path")
            change.fromValue = oldPath
            change.toValue = newPath
            change.duration = 0.3
            change.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            shape.add(change, forKey: "tailTransition")
        }
    }

    private func retargetSendOutline(from current: CGPath) -> Bool {
        guard let outline = shape.animation(forKey: "sendOutline") as? CAKeyframeAnimation,
              let paths = outline.values as? [CGPath], let times = outline.keyTimes,
              let curves = outline.timingFunctions else { return false }
        let now = shape.convertTime(CACurrentMediaTime(), from: nil)
        let elapsed = max(0, now - outline.beginTime)
        let remaining = outline.duration - elapsed
        guard remaining > 0,
              let first = times.firstIndex(where: { $0.doubleValue * outline.duration > elapsed }) else { return false }

        func tailControlY(_ path: CGPath) -> CGFloat {
            var index = 0
            var y: CGFloat = 0
            path.applyWithBlock { element in
                guard element.pointee.type == .addCurveToPoint else { return }
                if index == 12 { y = element.pointee.points[2].y }
                index += 1
            }
            return y
        }
        let flat = tailControlY(makeOutline(width: bounds.width, height: bounds.height, tailProgress: 0))
        let full = tailControlY(makeOutline(width: bounds.width, height: bounds.height, tailProgress: 1))
        let start = min(1, max(0, (tailControlY(current) - flat) / (full - flat)))
        let end: CGFloat = hasTail ? 1 : 0
        let progress = times[first...].map { ($0.doubleValue * outline.duration - elapsed) / remaining }
        let next = outline.copy() as! CAKeyframeAnimation
        next.beginTime = now
        next.duration = remaining
        next.keyTimes = [0] + progress.map { NSNumber(value: $0) }
        next.values = [current] + zip(paths[first...], progress).map { path, fraction in
            makeOutline(width: path.boundingBoxOfPath.width, height: bounds.height,
                        tailProgress: start + (end - start) * fraction)
        }
        next.timingFunctions = [CAMediaTimingFunction(name: .linear)] + Array(curves.dropFirst(first))
        shape.add(next, forKey: "sendOutline")
        return true
    }

    func animateSendWidth(from initialWidth: CGFloat) {
        let finalWidth = bounds.width
        let resize = CABasicAnimation(keyPath: "bounds.size")
        resize.fromValue = NSValue(cgSize: CGSize(width: initialWidth, height: bounds.height))
        resize.toValue = NSValue(cgSize: bounds.size)
        resize.duration = 0.4
        resize.speed = 2
        resize.fillMode = .backwards
        resize.timingFunction = CAMediaTimingFunction(controlPoints: 0.541951, 0, 0.58, 1)
        layer.add(resize, forKey: "bounds.width")

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.6
        fade.toValue = 1
        fade.duration = resize.duration
        fade.speed = resize.speed
        fade.fillMode = .both
        fade.timingFunction = CAMediaTimingFunction(name: .easeIn)
        gradient.add(fade, forKey: "opacity")

        // The local renderer redraws its vector mask as the throw balloon narrows.
        gradient.add(resize, forKey: "bounds.size")
        gradientContent.add(resize, forKey: "bounds.size")
        let crop = resize.copy() as! CABasicAnimation
        crop.keyPath = "contentsRect"
        let finalCrop = gradientContent.contentsRect
        let initialCropWidth = finalCrop.width * initialWidth / finalWidth
        crop.fromValue = NSValue(cgRect: CGRect(x: -initialCropWidth, y: finalCrop.minY,
                                               width: initialCropWidth, height: finalCrop.height))
        crop.toValue = NSValue(cgRect: finalCrop)
        gradientContent.add(crop, forKey: "sendContentsRect")
        let trackingResize = resize.copy() as! CABasicAnimation
        trackingResize.fromValue = NSValue(cgSize: CGSize(width: initialCropWidth,
                                                          height: gradientTracking.bounds.height))
        trackingResize.toValue = NSValue(cgSize: gradientTracking.bounds.size)
        gradientTracking.add(trackingResize, forKey: "bounds.size")
        let center = resize.copy() as! CABasicAnimation
        center.keyPath = "position"
        center.fromValue = NSValue(cgPoint: CGPoint(x: initialWidth / 2, y: gradient.position.y))
        center.toValue = NSValue(cgPoint: gradient.position)
        gradient.add(center, forKey: "position")
        center.fromValue = NSValue(cgPoint: CGPoint(x: initialWidth / 2, y: gradientTracking.position.y))
        center.toValue = NSValue(cgPoint: gradientTracking.position)
        gradientTracking.add(center, forKey: "position")
        let shapeFrame = shape.frame
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.anchorPoint = .zero
        shape.frame = shapeFrame
        CATransaction.commit()
        shape.add(resize, forKey: "bounds.size")
        // Sampled from ChatKit's throw mask. Shrink ends at 200 ms and tail growth spans 120–320 ms.
        let samples: [(time: Double, remainingWidth: CGFloat, tail: CGFloat)] = [
            (0, 1, 0), (0.3, 0.39498853, 0), (0.3125, 0.34758680, 0.00071676),
            (0.325, 0.30184981, 0.00294791), (0.3375, 0.25843219, 0.00675427),
            (0.35, 0.21788017, 0.01224433), (0.3625, 0.18059694, 0.01951136),
            (0.375, 0.14687729, 0.02866125), (0.3875, 0.11682961, 0.03980454),
            (0.4, 0.09051025, 0.05306816), (0.4125, 0.06785852, 0.06856402),
            (0.425, 0.04878034, 0.08641947), (0.4375, 0.03312398, 0.10675631),
            (0.45, 0.02072124, 0.12969694), (0.4625, 0.01139003, 0.15535889),
            (0.475, 0.00494653, 0.18383184), (0.4875, 0.00120867, 0.21518386),
            (0.5, 0, 0.24943672), (0.8, 0, 1), (1, 0, 1)
        ]
        let curves: [(Float, Float, Float, Float)] = [
            (0.515282, 0, 0.757247, 0.537909),
            (0.332863, 0.336979, 0.665787, 0.670799),
            (0.331665, 0.338541, 0.664598, 0.672368),
            (0.330554, 0.340169, 0.663504, 0.674),
            (0.329573, 0.341876, 0.662547, 0.67571),
            (0.32875, 0.34369, 0.661751, 0.677527),
            (0.328092, 0.345656, 0.661122, 0.679497),
            (0.327595, 0.347841, 0.660654, 0.681689),
            (0.327241, 0.350352, 0.660329, 0.684212),
            (0.327012, 0.353348, 0.660126, 0.687227),
            (0.326885, 0.357087, 0.660024, 0.690998),
            (0.32684, 0.362012, 0.66, 0.69597),
            (0.326858, 0.368949, 0.660037, 0.702983),
            (0.326924, 0.379664, 0.66012, 0.713826),
            (0.327024, 0.398736, 0.660235, 0.733138),
            (0.327149, 0.44291, 0.660373, 0.777888),
            (0.32729, 0.662115, 0.660526, 1),
            (0.345549, 0.394624, 0.528153, 1),
        ]
        assert(samples.count == curves.count + 2)
        let outline = CAKeyframeAnimation(keyPath: "path")
        outline.keyTimes = samples.map { NSNumber(value: $0.time) }
        outline.values = samples.map { sample in
            makeOutline(width: finalWidth + (initialWidth - finalWidth) * sample.remainingWidth,
                        height: bounds.height, tailProgress: hasTail ? sample.tail : 0)
        }
        outline.duration = resize.duration
        outline.beginTime = shape.convertTime(CACurrentMediaTime(), from: nil)
        outline.fillMode = resize.fillMode
        outline.timingFunctions = curves.map {
            CAMediaTimingFunction(controlPoints: $0.0, $0.1, $0.2, $0.3)
        } + [CAMediaTimingFunction(name: .linear)]
        shape.add(outline, forKey: "sendOutline")
    }

    func measuredSize(maximumWidth: CGFloat) -> CGSize {
        let textWidth = max(1, maximumWidth - 28)
        let measured = textView.attributedText.boundingRect(with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
                                                            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        let width = min(maximumWidth, max(62, ceil(measured.width) + 28))
        let height = textView.sizeThatFits(CGSize(width: max(1, width - 18), height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: max(CKTranscriptBalloonCell.fixtureHeight, ceil(height) + 7))
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard outgoing else { return }
        gradientContent.removeAnimation(forKey: "matchmove")
        guard let reference = window?.rootViewController?.view,
              let matchClass = NSClassFromString("CAMatchMoveAnimation") as? NSObject.Type,
              let match = (matchClass as AnyObject).perform(NSSelectorFromString("animation"))?
                  .takeUnretainedValue() as? CAAnimation else { return }
        match.setValue("contentsRect.origin", forKey: "keyPath")
        match.setValue(reference.layer, forKey: "sourceLayer")
        match.setValue([NSValue(cgPoint: .zero)], forKey: "sourcePoints")
        match.setValue("absolute", forKey: "beginTimeMode")
        match.setValue(true, forKey: "additive")
        match.setValue(true, forKey: "targetsSuperlayer")
        match.duration = .infinity
        gradientContent.add(match, forKey: "matchmove")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if outgoing {
            gradient.frame = bounds
            let referenceWidth = max(1, window?.bounds.width ?? 402)
            let referenceHeight: CGFloat = 817
            let width = bounds.width / referenceWidth
            let height = bounds.height / referenceHeight
            gradientTracking.bounds = CGRect(x: 0, y: 0, width: width, height: height)
            gradientTracking.position = CGPoint(x: bounds.midX, y: bounds.midY)
            gradientTracking.setAffineTransform(CGAffineTransform(scaleX: -referenceWidth, y: -referenceHeight))
            gradientContent.bounds = bounds
            gradientContent.setAffineTransform(CGAffineTransform(scaleX: 1 / referenceWidth, y: 1 / referenceHeight))
            gradientContent.contentsRect = CGRect(x: -width, y: -height, width: width, height: height)
        }
        shape.frame = bounds
        shape.path = makeOutline(width: bounds.width, height: bounds.height)
        let tailHeight = CKTranscriptBalloonCell.fixtureHeight - (40 + 1.0 / 3)
        textView.frame = CGRect(x: Self.textOriginX, y: 0,
                                width: bounds.width - 2 * Self.textOriginX, height: bounds.height - tailHeight)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }
}

private final class SendFlightOverlay: UIView {
    private var trackingLink: CADisplayLink?
    private weak var target: UIView?
    private weak var flight: UIView?
    private var destination = CGRect.zero
    private var launchY: CGFloat = 0

    func follow(_ target: UIView, flight: UIView, destination: CGRect, launchY: CGFloat) {
        self.target = target
        self.flight = flight
        self.destination = destination
        self.launchY = launchY
        let link = CADisplayLink(target: self, selector: #selector(updateDestination))
        trackingLink = link
        link.add(to: .main, forMode: .common)
    }

    @objc private func updateDestination() {
        guard let host = superview, let target, target.window != nil, let flight else {
            removeFromSuperview()
            return
        }
        guard let visibleTarget = target.layer.presentation(),
              let visibleHost = host.layer.presentation() else { return }
        let live = visibleTarget.convert(visibleTarget.bounds, to: visibleHost)
        let dx = live.maxX - destination.maxX
        let dy = live.midY - destination.midY
        let correction: CATransform3D
        if dx == 0 && dy == 0 {
            correction = CATransform3DIdentity
        } else {
            guard let visibleFlight = flight.layer.presentation() else { return }
            let distance = destination.midY - launchY
            let progress = distance == 0 ? 1 : (visibleFlight.position.y - launchY) / distance
            let weight = min(1, max(0, progress))
            correction = CATransform3DMakeTranslation(dx * weight, dy * weight, 0)
        }
        guard !CATransform3DEqualToTransform(layer.sublayerTransform, correction) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.sublayerTransform = correction
        CATransaction.commit()
    }

    override func removeFromSuperview() {
        trackingLink?.invalidate()
        trackingLink = nil
        super.removeFromSuperview()
    }
}

@objc(CKTranscriptBalloonCell)
final class CKTranscriptBalloonCell: UICollectionViewCell {
    static let fixtureHeight: CGFloat = 47.120810302734377
    private var balloon: CKTextBalloonView?
    private weak var flyingBalloon: CKTextBalloonView?
    private var measuredBalloon: (containerWidth: CGFloat, size: CGSize)?
    private var outgoing = false
    private var isFixture = false

    func configure(outgoing: Bool, text: String, isFixture: Bool, hasTail: Bool = true) {
        if let balloon, self.outgoing == outgoing, flyingBalloon == nil {
            balloon.reuse(text: text, hasTail: hasTail)
        } else {
            balloon?.removeFromSuperview()
            let balloon = CKTextBalloonView(frame: .zero, outgoing: outgoing, text: text, hasTail: hasTail)
            self.balloon = balloon
            contentView.addSubview(balloon)
        }
        self.outgoing = outgoing
        self.isFixture = isFixture
        flyingBalloon = nil
        measuredBalloon = nil
        isAccessibilityElement = !isFixture
        accessibilityIdentifier = isFixture ? nil : "transcriptMessage"
        accessibilityLabel = isFixture ? nil : text
        setNeedsLayout()
    }

    func setHasTail(_ hasTail: Bool, animated: Bool) {
        flyingBalloon?.setHasTail(hasTail, animated: animated)
        balloon?.setHasTail(hasTail, animated: animated)
    }

    func animateSend(from sourceInWindow: CGRect, behind entryView: CKMessageEntryView) {
        var started = false
        UIView.performWithoutAnimation {
            started = beginSendFlight(from: sourceInWindow, behind: entryView)
        }
        if started { entryView.animateSendGlass() }
    }

    private func beginSendFlight(from sourceInWindow: CGRect, behind entryView: CKMessageEntryView) -> Bool {
        layoutIfNeeded()
        guard let balloon, !balloon.bounds.isEmpty,
              let entryContainer = entryView.superview, let host = entryContainer.superview else { return false }
        let animationContainer = SendFlightOverlay(frame: host.bounds)
        animationContainer.layer.speed = Float(1 / animationDragCoefficient())
        animationContainer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        animationContainer.isUserInteractionEnabled = false
        animationContainer.accessibilityElementsHidden = true
        host.insertSubview(animationContainer, belowSubview: entryContainer)
        let destination = balloon.convert(balloon.bounds, to: animationContainer)
        // ChatKit moves the supplementary container while the child balloon morphs.
        let motionView = UIView(frame: destination)
        motionView.layer.anchorPoint = CGPoint(x: 1, y: 0.5)
        motionView.frame = destination
        animationContainer.addSubview(motionView)
        let flight = CKTextBalloonView(frame: motionView.bounds, outgoing: true,
                                       text: balloon.messageText, hasTail: balloon.hasTail)
        flyingBalloon = flight
        flight.isUserInteractionEnabled = false
        flight.accessibilityElementsHidden = true
        flight.layer.anchorPoint = CGPoint(x: 1, y: 0.5)
        flight.frame = motionView.bounds
        motionView.addSubview(flight)
        flight.layoutIfNeeded()
        balloon.isHidden = true

        let layer = motionView.layer
        let source = animationContainer.convert(sourceInWindow, from: nil)
        let sourceX = source.maxX
        let sourceY = source.minY + destination.height * 0.5
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak balloon, weak animationContainer] in
            UIView.performWithoutAnimation {
                balloon?.isHidden = false
                animationContainer?.removeFromSuperview()
            }
        }
        addSendSpring("position.x", from: sourceX, to: layer.position.x, on: layer)
        addSendSpring("position.y", from: sourceY, to: layer.position.y, delay: 0.055, on: layer)
        flight.animateSendWidth(from: source.width)
        CATransaction.commit()
        animationContainer.follow(balloon, flight: motionView, destination: destination, launchY: sourceY)
        return true
    }

    private func addSendSpring(_ keyPath: String, from: CGFloat, to: CGFloat, delay: CFTimeInterval = 0, on layer: CALayer) {
        let spring = CASpringAnimation(keyPath: keyPath)
        spring.fromValue = from
        spring.toValue = to
        spring.mass = 1
        spring.stiffness = 141.75909
        spring.damping = UIAccessibility.isReduceMotionEnabled ? 23.8125 : 17.35028
        spring.beginTime = delay
        spring.duration = spring.settlingDuration
        spring.fillMode = .backwards
        if delay == 0 {
            layer.add(spring, forKey: keyPath)
        } else {
            let group = CAAnimationGroup()
            group.animations = [spring]
            group.duration = delay + spring.duration
            layer.add(group, forKey: keyPath)
        }
    }

    private func balloonSize(for width: CGFloat) -> CGSize {
        if isFixture {
            return CGSize(width: (outgoing ? 161 : 176) + 2.0 / 3, height: Self.fixtureHeight)
        }
        if let measuredBalloon, measuredBalloon.containerWidth == width { return measuredBalloon.size }
        guard let balloon else { return .zero }
        // shortcut: leave room on the opposite side until the native width cap is verified.
        let size = balloon.measuredSize(maximumWidth: max(1, width - 64))
        measuredBalloon = (width, size)
        return size
    }

    override func preferredLayoutAttributesFitting(_ layoutAttributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        if !isFixture {
            layoutAttributes.size.height = ceil(balloonSize(for: layoutAttributes.size.width).height)
        }
        return layoutAttributes
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = balloonSize(for: contentView.bounds.width)
        let x = outgoing ? contentView.bounds.width - 16 - size.width : 16
        balloon?.frame = CGRect(origin: CGPoint(x: x, y: 0), size: size)
    }
}
