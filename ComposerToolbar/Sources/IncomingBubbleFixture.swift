import UIKit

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
    @objc private(set) var hasTail: Bool
    var messageText: String { textView.text }
    static let textOriginX: CGFloat = 9

    private func makeOutline(width: CGFloat, height: CGFloat) -> CGPath {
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
        if !hasTail {
            // The tailless path has the same command count and replaces the lower-left section.
            segments.replaceSubrange(8...15, with: [
                (0, 22.696544064245643, 0.48530899167985808, 25.226263253692661, 1.4300841546867389, 27.598004101496535),
                (2.0890909830729072, 29.312780380249023, 2.9850870768229072, 30.908639907836914, 4.0800577799479072, 32.347171783447266),
                (5.1809488932291572, 33.793472290039062, 6.4829661051432197, 35.080738067626953, 7.9475199381510322, 36.169937133789062),
                (9.3926493326822822, 37.244686126708984, 10.996012369791657, 38.126583099365234, 12.720530192057282, 38.778125762939453),
                (14.623560587565095, 39.379859924316406, 16.472681681315095, 39.741641998291016, 18.570521036783845, 39.959156036376953),
                (20.32726542154947, 40.141307830810547, 22.258433024088532, 40.222286224365234, 24.541712443033845, 40.258289337158203),
                (26.369394938151032, 40.287109375, 28.422693888346345, 40.287109375, 30.792750040690095, 40.287109375),
                (30.792750040690095, 40.287109375, 145.87391964029948, 40.287109375, 145.87391964029948, 40.287109375)
            ])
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
            gradient.contents = UIImage(named: "outgoing-gradient-backing")?.cgImage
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
        textView.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.preferredFont(forTextStyle: UIFont.TextStyle(rawValue: "UICTFontTextStyleShortBody")),
            .foregroundColor: UIColor.white
        ])
        addSubview(textView)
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
            // shortcut: morph the recovered outlines until the native layer transition is reconstructed.
            let change = CABasicAnimation(keyPath: "path")
            change.fromValue = oldPath
            change.toValue = newPath
            change.duration = 0.3
            change.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            shape.add(change, forKey: "tailTransition")
        }
    }

    func animateSendWidth(from initialWidth: CGFloat, at time: CFTimeInterval) {
        let finalWidth = bounds.width
        let resize = CABasicAnimation(keyPath: "bounds.size")
        resize.fromValue = NSValue(cgSize: CGSize(width: initialWidth, height: bounds.height))
        resize.toValue = NSValue(cgSize: bounds.size)
        resize.duration = 0.4
        resize.speed = 2
        resize.beginTime = time
        resize.fillMode = .backwards
        resize.timingFunction = CAMediaTimingFunction(controlPoints: 0.541951, 0, 0.58, 1)
        layer.add(resize, forKey: "bounds.width")

        // The local renderer redraws its vector mask as the throw balloon narrows.
        for sublayer in [gradient, shape] {
            let frame = sublayer.frame
            sublayer.anchorPoint = .zero
            sublayer.frame = frame
            sublayer.add(resize, forKey: "bounds.width")
        }
        let outline = CABasicAnimation(keyPath: "path")
        outline.fromValue = makeOutline(width: initialWidth, height: bounds.height)
        outline.toValue = makeOutline(width: finalWidth, height: bounds.height)
        outline.duration = resize.duration
        outline.speed = resize.speed
        outline.beginTime = time
        outline.fillMode = resize.fillMode
        outline.timingFunction = resize.timingFunction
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

    override func layoutSubviews() {
        super.layoutSubviews()
        if outgoing {
            gradient.frame = bounds
            let referenceHeight: CGFloat = 817
            let transcriptY = convert(bounds, to: nil).minY
            let fraction = min(1, bounds.height / referenceHeight)
            gradient.contentsRect = CGRect(x: 0, y: min(1 - fraction, max(0, transcriptY / referenceHeight)),
                                           width: 1, height: fraction)
        }
        shape.frame = bounds
        shape.path = makeOutline(width: bounds.width, height: bounds.height)
        let tailHeight = CKTranscriptBalloonCell.fixtureHeight - (40 + 1.0 / 3)
        textView.frame = CGRect(x: Self.textOriginX, y: 0,
                                width: bounds.width - 2 * Self.textOriginX, height: bounds.height - tailHeight)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }
}

@objc(CKTranscriptBalloonCell)
final class CKTranscriptBalloonCell: UICollectionViewCell {
    static let fixtureHeight: CGFloat = 47.120810302734377
    private var balloon: CKTextBalloonView?
    private var outgoing = false
    private var isFixture = false

    func configure(outgoing: Bool, text: String, isFixture: Bool, hasTail: Bool = true) {
        self.outgoing = outgoing
        self.isFixture = isFixture
        balloon?.removeFromSuperview()
        let balloon = CKTextBalloonView(frame: .zero, outgoing: outgoing, text: text, hasTail: hasTail)
        self.balloon = balloon
        contentView.addSubview(balloon)
        isAccessibilityElement = !isFixture
        accessibilityIdentifier = isFixture ? nil : "transcriptMessage"
        accessibilityLabel = isFixture ? nil : text
        setNeedsLayout()
    }

    func setHasTail(_ hasTail: Bool, animated: Bool) {
        balloon?.setHasTail(hasTail, animated: animated)
    }

    func animateSend(from sourceInWindow: CGRect) {
        layoutIfNeeded()
        guard let balloon, let window, !balloon.bounds.isEmpty else { return }
        let destination = balloon.convert(balloon.bounds, to: window)
        let flight = CKTextBalloonView(frame: destination, outgoing: true,
                                       text: balloon.messageText, hasTail: balloon.hasTail)
        flight.isUserInteractionEnabled = false
        flight.accessibilityElementsHidden = true
        flight.layer.anchorPoint = CGPoint(x: 1, y: 0.5)
        flight.frame = destination
        window.addSubview(flight)
        flight.layoutIfNeeded()
        balloon.isHidden = true

        let layer = flight.layer
        let source = window.convert(sourceInWindow, from: nil)
        let sourceX = destination.maxX
        let sourceY = source.minY + destination.height * 0.5
        let start = layer.convertTime(CACurrentMediaTime(), from: nil)
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak balloon, weak flight] in
            flight?.removeFromSuperview()
            balloon?.isHidden = false
        }
        addSendSpring("position.x", from: sourceX, to: layer.position.x, at: start, on: layer)
        addSendSpring("position.y", from: sourceY, to: layer.position.y, at: start + 0.055, on: layer)
        flight.animateSendWidth(from: source.width, at: start)
        CATransaction.commit()
    }

    private func addSendSpring(_ keyPath: String, from: CGFloat, to: CGFloat, at time: CFTimeInterval, on layer: CALayer) {
        let spring = CASpringAnimation(keyPath: keyPath)
        spring.fromValue = from
        spring.toValue = to
        spring.mass = 1
        spring.stiffness = 141.75909
        spring.damping = UIAccessibility.isReduceMotionEnabled ? 23.8125 : 17.35028
        spring.beginTime = time
        spring.duration = spring.settlingDuration
        spring.fillMode = .backwards
        layer.add(spring, forKey: keyPath)
    }

    private func balloonSize(for width: CGFloat) -> CGSize {
        if isFixture {
            return CGSize(width: (outgoing ? 161 : 176) + 2.0 / 3, height: Self.fixtureHeight)
        }
        // shortcut: leave room on the opposite side until the native width cap is verified.
        return balloon?.measuredSize(maximumWidth: max(1, width - 64)) ?? .zero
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
