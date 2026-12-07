import SwiftUI
import UIKit
import PhotosUI
import Observation
import UniformTypeIdentifiers

private let entryHeight: CGFloat = 121 / 3
private let composerRestingInset: CGFloat = 28
private let composerInputInset: CGFloat = 16
private let composerButtonGap: CGFloat = 12

private final class DSHComposerAttachment: NSTextAttachment {
    let identifier: String
    init(identifier: String, image: UIImage) {
        self.identifier = identifier
        super.init(data: nil, ofType: nil)
        self.image = image
        bounds = CGRect(origin: .zero, size: image.size)
    }
    required init?(coder: NSCoder) { nil }
}

private let dshAttachmentSeparator = NSAttributedString.Key("DSHAttachmentSeparator")

@objc(CKMessageEntryViewContainerView)
final class CKMessageEntryViewContainerView: UIView {
    var didLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        didLayout?()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}
@objc(CKMessageEntryClipView)
final class CKMessageEntryClipView: UIView {}

@objc(CKMessageEntryViewButtonContainerView)
final class CKMessageEntryViewButtonContainerView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}

final class CKGlassSendMenuButton: UIButton {
    static let buttonSize = CGSize(width: 40, height: 40)

    override init(frame: CGRect) {
        super.init(frame: frame)
        var style = Configuration.plain()
        style.background.backgroundColor = .clear
        style.cornerStyle = .capsule
        style.image = Self.plusImage(enabled: true)
        configuration = style
        automaticallyUpdatesConfiguration = true
        configurationUpdateHandler = { button in
            guard var style = button.configuration else { return }
            style.image = Self.plusImage(enabled: button.isEnabled)
            button.configuration = style
        }
        accessibilityLabel = "add"
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    private static func plusImage(enabled: Bool) -> UIImage? {
        let size = UIImage.SymbolConfiguration(pointSize: 19, weight: .regular, scale: .medium)
        let color = UIImage.SymbolConfiguration(hierarchicalColor: enabled ? .label : .quaternaryLabel)
        return UIImage(systemName: "plus", withConfiguration: size.applying(color))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height * 0.5
    }
}

@objc(CKGlassSendButton)
final class CKGlassSendButton: UIButton {
    static let buttonSize = CGSize(width: 38, height: 28)
    static func coverSpace(displayScale: CGFloat) -> CGFloat {
        6 + 1 / max(displayScale, 1)
    }
    var usesNeutralColors = false {
        didSet { setNeedsUpdateConfiguration() }
    }
    var stopsGeneration = false {
        didSet { setNeedsUpdateConfiguration() }
    }
    var isProcessing = false {
        didSet { setNeedsUpdateConfiguration() }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        var style = Configuration.filled()
        style.cornerStyle = .capsule
        style.image = UIImage(systemName: "arrow.up", withConfiguration:
            UIImage.SymbolConfiguration(pointSize: CKDefaultSendSymbolFont().pointSize, weight: .bold, scale: .medium))
        style.baseForegroundColor = .white
        style.baseBackgroundColor = .blue
        configuration = style
        configurationUpdateHandler = { [weak self] button in
            guard let self, var style = button.configuration else { return }
            style.image = UIImage(systemName: stopsGeneration ? "stop.fill" : "arrow.up", withConfiguration:
                UIImage.SymbolConfiguration(pointSize: stopsGeneration ? 12 : CKDefaultSendSymbolFont().pointSize, weight: .bold, scale: .medium))
            style.showsActivityIndicator = isProcessing
            button.accessibilityLabel = isProcessing ? "Sending" : (stopsGeneration ? "Stop" : "Send")
            style.baseBackgroundColor = usesNeutralColors ? .label : UIColor(named: "CKBlueBalloonColor1")
            let ink: UIColor = button.traitCollection.userInterfaceStyle == .dark ? .black : .white
            style.imageColorTransformer = usesNeutralColors ? UIConfigurationColorTransformer { _ in ink } : nil
            style.baseForegroundColor = usesNeutralColors ? ink : .white
            if usesNeutralColors { style.contentInsets = .zero }
            button.configuration = style
        }
        isExclusiveTouch = true
        accessibilityIdentifier = "sendButton"
        accessibilityLabel = "Send"
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }
    override var intrinsicContentSize: CGSize { Self.buttonSize }
    override func sizeThatFits(_ size: CGSize) -> CGSize { Self.buttonSize }
}

@objc(CKMessageEntryContentView)
final class CKMessageEntryContentView: UIScrollView, UITextViewDelegate {
    let textView = CKMessageEntryRichTextView.messageBodyEntry()
    private let clearPluginButton = CKMaterialCloseButton(frame: .zero)
    private let pluginDividerLine = UIView(frame: .zero)
    private var needsTextLayout = true
    private var lastTextWidth: CGFloat?
    var transitionTextWidth: CGFloat? {
        didSet {
            needsTextLayout = true
            setNeedsLayout()
        }
    }
    var onTextChange: (() -> Void)?
    var limitsVisibleLines = false

    var needsFullscreenEditor: Bool {
        guard limitsVisibleLines, !plainText.isEmpty, let lineHeight = textView.font?.lineHeight else {
            return false
        }
        let insets = textView.textContainerInset
        return measuredTextSize(containerWidth: bounds.width).height > insets.top + 3 * lineHeight + insets.bottom + 0.5
    }

    private var visibleTextHeight: CGFloat {
        let insets = textView.textContainerInset
        let lineHeight = (textView.font ?? UIFont.preferredFont(forTextStyle: .body)).lineHeight
        return insets.top + lineHeight * 8 + insets.bottom
    }
    var onAttachmentIDsChanged: ((Set<String>) -> Void)?

    var plainText: String {
        let contents = textView.attributedText ?? NSAttributedString(string: "")
        let identifiers = attachmentIDs
        var result = ""
        contents.enumerateAttributes(in: NSRange(location: 0, length: contents.length)) { attributes, range, _ in
            guard !(attributes[.attachment] is DSHComposerAttachment) else { return }
            if let identifier = attributes[dshAttachmentSeparator] as? String, identifiers.contains(identifier) { return }
            result += (contents.string as NSString).substring(with: range)
        }
        return result
    }

    var attachmentIDs: Set<String> {
        let contents = textView.attributedText ?? NSAttributedString(string: "")
        var identifiers = Set<String>()
        contents.enumerateAttribute(.attachment, in: NSRange(location: 0, length: contents.length)) { value, _, _ in
            if let attachment = value as? DSHComposerAttachment { identifiers.insert(attachment.identifier) }
        }
        return identifiers
    }

    func synchronizeAttachments(files: [DSHRemote.UploadAttachment], photos: [(identifier: String, image: UIImage)]) {
        let desired = Set(files.map(\.id) + photos.map(\.identifier))
        let contents = NSMutableAttributedString(attributedString: textView.attributedText ?? NSAttributedString(string: ""))
        let selected = textView.selectedRange
        var cursor = min(selected.location + selected.length, contents.length)
        var removed: [NSRange] = []
        contents.enumerateAttributes(in: NSRange(location: 0, length: contents.length)) { attributes, range, _ in
            let id = (attributes[.attachment] as? DSHComposerAttachment)?.identifier ?? (attributes[dshAttachmentSeparator] as? String)
            if let id, !desired.contains(id) { removed.append(range) }
        }
        for range in removed.reversed() {
            contents.deleteCharacters(in: range)
            if cursor > range.location { cursor -= min(range.length, cursor - range.location) }
        }
        let existing = attachmentIDs
        let insertion = NSMutableAttributedString(string: "")
        let width = max(1, measuredTextSize(containerWidth: bounds.width).width - 12)
        let font = textView.font ?? UIFont.preferredFont(forTextStyle: .body)
        func append(_ identifier: String, _ image: UIImage) {
            let attachment = NSMutableAttributedString(attachment: DSHComposerAttachment(identifier: identifier, image: image))
            attachment.addAttribute(.font, value: font, range: NSRange(location: 0, length: attachment.length))
            insertion.append(attachment)
            insertion.append(NSAttributedString(string: "\n", attributes: [.font: font, dshAttachmentSeparator: identifier]))
        }
        for file in files where !existing.contains(file.id) {
            let type = UTType(filenameExtension: (file.name as NSString).pathExtension)?.identifier ?? UTType.data.identifier
            let preview = CKMakeFileAttachmentView(file.name, type, UInt(file.data.count)) ?? {
                let label = UILabel()
                label.text = file.name
                label.textColor = .label
                label.numberOfLines = 2
                return label
            }()
            let measured = preview.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            let size = CGSize(width: max(1, measured.width), height: max(1, measured.height))
            preview.frame = CGRect(origin: .zero, size: size)
            preview.layoutIfNeeded()
            append(file.id, UIGraphicsImageRenderer(size: size).image { preview.layer.render(in: $0.cgContext) })
        }
        for photo in photos where !existing.contains(photo.identifier) {
            let imageSize = photo.image.size
            guard imageSize.width > 0, imageSize.height > 0 else { continue }
            let scale = min(1, width / imageSize.width)
            let size = CGSize(width: ceil(imageSize.width * scale), height: ceil(imageSize.height * scale))
            let preview = UIImageView(image: photo.image)
            preview.frame = CGRect(origin: .zero, size: size)
            preview.contentMode = .scaleAspectFill
            preview.clipsToBounds = true
            CKSetContinuousCornerRadius(preview, 18.5)
            append(photo.identifier, UIGraphicsImageRenderer(size: size).image { preview.layer.render(in: $0.cgContext) })
        }
        guard !removed.isEmpty || insertion.length > 0 else { return }
        contents.insert(insertion, at: cursor)
        textView.attributedText = contents
        textView.selectedRange = NSRange(location: cursor + insertion.length, length: 0)
        var typing = textView.typingAttributes
        typing.removeValue(forKey: .attachment)
        typing.removeValue(forKey: dshAttachmentSeparator)
        typing[.font] = font
        typing[.foregroundColor] = textView.textColor ?? UIColor.label
        textView.typingAttributes = typing
        textViewDidChange(textView)
    }

    override var frame: CGRect {
        didSet {
            if frame.size != oldValue.size { needsTextLayout = true }
        }
    }

    override var bounds: CGRect {
        didSet {
            if bounds.size != oldValue.size { needsTextLayout = true }
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        scrollsToTop = false
        isOpaque = false
        contentInsetAdjustmentBehavior = .never
        scrollIndicatorInsets = UIEdgeInsets(top: 17, left: 0, bottom: 17, right: 5)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: CKMessageEntryContentView, _) in
            view.needsTextLayout = true
            view.setNeedsLayout()
            view.onTextChange?()
        }
        textView.delegate = self
        addSubview(textView)
        clearPluginButton.bounds.size = CGSize(width: 24, height: 24)
        clearPluginButton.accessibilityIdentifier = "clearPluginButton"
        clearPluginButton.isExclusiveTouch = false
        clearPluginButton.alpha = 0
        addSubview(clearPluginButton)
        pluginDividerLine.backgroundColor = CKEntryFieldBorderColor()
        pluginDividerLine.isHidden = true
        addSubview(pluginDividerLine)
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let measured = measuredTextSize(containerWidth: size.width).height
        return CGSize(width: size.width, height: (limitsVisibleLines && attachmentIDs.isEmpty ? min(measured, visibleTextHeight) : measured))
    }

    private func measuredTextSize(containerWidth: CGFloat) -> CGSize {
        let sendInset = CKGlassSendButton.buttonSize.width + CKGlassSendButton.coverSpace(displayScale: traitCollection.displayScale)
        let width = transitionTextWidth ?? max(0, containerWidth - 11 - sendInset)
        let measured = textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(entryHeight, measured.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = measuredTextSize(containerWidth: bounds.width)
        guard needsTextLayout || lastTextWidth != size.width else { return }
        lastTextWidth = size.width
        textView.placeHolderWidth = max(0, size.width - 10)
        let textInsets = textView.textContainerInset
        var textFrame = CGRect(origin: CGPoint(x: 11 - textInsets.left, y: 0), size: size)
        if limitsVisibleLines,
           size.height <= entryHeight + 1 / max(1, traitCollection.displayScale),
           let font = textView.font {
            let scale = max(1, traitCollection.displayScale)
            let offset = (size.height - font.lineHeight) / 2 - textInsets.top
            textFrame.origin.y += (offset * scale).rounded() / scale
        }
        textView.frame = textFrame
        let totalHeight = size.height
        contentSize = CGSize(width: bounds.width, height: totalHeight)
        isScrollEnabled = totalHeight > bounds.height + 1
        needsTextLayout = false
    }

    func textViewDidBeginEditing(_ textView: UITextView) { onTextChange?() }

    func textViewDidEndEditing(_ textView: UITextView) { onTextChange?() }

    func textViewDidChange(_ textView: UITextView) {
        let identifiers = attachmentIDs
        onAttachmentIDsChanged?(identifiers)
        needsTextLayout = true
        setNeedsLayout()
        onTextChange?()
    }
}

@objc protocol CKMessageEntryViewDelegate: AnyObject {
    @objc(messageEntryView:didMoveToWindow:)
    func messageEntryView(_ entry: CKMessageEntryView, didMoveToWindow window: UIWindow?)
    func messageEntryView(_ entry: CKMessageEntryView, didSelectPlusButton button: UIButton)
    func messageEntryView(_ entry: CKMessageEntryView, didLongPressPlusButton button: UIView)
    func messageEntryViewDidChange(_ entry: CKMessageEntryView)
    func messageEntryViewSendButtonHit(_ entry: CKMessageEntryView)
}

@objc(CKMessageEntryView)
final class CKMessageEntryView: UIView {
    weak var delegate: CKMessageEntryViewDelegate?
    let inputButtonContainerView = CKMessageEntryViewButtonContainerView()
    let plusButton = CKGlassSendMenuButton(frame: .zero)
    let contentClipView = CKMessageEntryClipView()
    let contentView = CKMessageEntryContentView()
    let glassSendButton = CKGlassSendButton(frame: .zero)
    var remoteRunning = false
    var remoteSending = false
    private weak var transitionControls: UIView?
    private weak var transitionTextViewport: UIView?
    private weak var transitionTextPortal: UIView?
    private let audioButton = CKEntryViewButton(type: .audio)
    private let dictationButton = CKEntryViewButton(type: .dictation)
    private let hintLabel = UILabel()
    var horizontalMargin: CGFloat = 28 { didSet { setNeedsLayout() } }
    var bottomCoverInset: CGFloat = 28
    private lazy var sendKeyCommands = [
        makeSendKeyCommand(input: "\u{3}", modifiers: []),
        makeSendKeyCommand(input: "\r", modifiers: []),
        makeSendKeyCommand(input: "\r", modifiers: .alphaShift)
    ]

    override var keyCommands: [UIKeyCommand]? { sendKeyCommands }

    private func makeSendKeyCommand(input: String, modifiers: UIKeyModifierFlags) -> UIKeyCommand {
        let command = UIKeyCommand(input: input, modifierFlags: modifiers, action: #selector(keyCommandSend(_:)))
        command.wantsPriorityOverSystemBehavior = true
        return command
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        accessibilityIdentifier = "MessageEntryView"
        _background = _GlassGroup(foreground: false)
        inputButtonContainerView.tintColor = UIColor(named: "EntryFieldButtonColor")
        addSubview(inputButtonContainerView)
        inputButtonContainerView.addSubview(plusButton)
        plusButton.addTarget(self, action: #selector(didSelectPlusButton(_:)), for: .touchUpInside)
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(plusButtonLongPressed(_:)))
        longPress.minimumPressDuration = 0.5
        plusButton.addGestureRecognizer(longPress)
        contentClipView.clipsToBounds = true
        CKSetContinuousCornerRadius(contentClipView, 40 * 0.5)
        addSubview(contentClipView)
        contentClipView.addSubview(contentView)
        contentClipView.addSubview(glassSendButton)
        glassSendButton.addTarget(self, action: #selector(touchUpInsideSendButton(_:)), for: .touchUpInside)
        contentClipView.addSubview(audioButton)
        hintLabel.text = "Tap and hold to record and send audio"
        hintLabel.numberOfLines = 0
        hintLabel.textAlignment = .natural
        hintLabel.font = .preferredFont(forTextStyle: .footnote)
        hintLabel.adjustsFontSizeToFitWidth = true
        hintLabel.textColor = .label
        hintLabel.isOpaque = false
        hintLabel.alpha = 0
        hintLabel.isHidden = true
        contentClipView.addSubview(hintLabel)
        contentClipView.addSubview(dictationButton)
        contentView.onTextChange = { [weak self] in self?.updateSendButton() }
        updateSendButton()
        applyDefaultGlass()
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    func applyDefaultGlass() {
        let glass = _Glass(.regular.adaptive(true), smoothness: 12).flexible(true)
        contentClipView._background = glass
        plusButton._background = glass
    }

    private var sendGlassGeneration = 0

    func animateSendGlass() {
        sendGlassGeneration += 1
        let generation = sendGlassGeneration
        contentClipView._background = _Glass(.regular.subvariant("entryField"), smoothness: 0).id(1337)
        setNeedsLayout()
        layoutIfNeeded()
        let timing = UISpringTimingParameters(mass: 2, stiffness: 447, damping: 49, initialVelocity: .zero)
        let settlingDuration = (timing.value(forKey: "settlingDuration") as! NSNumber).doubleValue
        let placeholder: UILabel? = contentView.textView._placeholderLabel()
        let duration = 0.3
        let delay = 0.1 + 0.02 * settlingDuration
        let blurKey = "sendPlaceholderBlur"
        let opacityKey = "sendPlaceholderOpacity"
        let placeholderLayer = placeholder?.layer
        let startingOpacity = placeholderLayer?.animation(forKey: opacityKey) == nil
            ? 0 : placeholderLayer?.presentation()?.opacity ?? 0
        if let layer = placeholderLayer {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            CKSetSendPlaceholderBlur(layer, true)
            let blur = CABasicAnimation(keyPath: "filters.ckSendPlaceholderBlur.inputRadius")
            let clock = Double(animationDragCoefficient())
            blur.fromValue = 12 * (1 - Double(startingOpacity))
            blur.toValue = 0
            blur.beginTime = layer.convertTime(CACurrentMediaTime() + delay * clock, from: nil)
            blur.duration = duration * clock
            blur.fillMode = .backwards
            blur.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            let opacity = blur.copy() as! CABasicAnimation
            opacity.keyPath = "opacity"
            opacity.fromValue = startingOpacity
            opacity.toValue = 1
            layer.add(opacity, forKey: opacityKey)
            layer.add(blur, forKey: blurKey)
            CATransaction.commit()
        }
        UIView.animate(withDuration: duration, delay: delay,
                       options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.contentClipView._background = _Glass(.regular.adaptive(true), smoothness: 12)
                .flexible(true).id(1337)
            self.setNeedsLayout()
            self.layoutIfNeeded()
        } completion: { finished in
            guard self.sendGlassGeneration == generation else { return }
            if let layer = placeholder?.layer {
                layer.removeAnimation(forKey: opacityKey)
                layer.removeAnimation(forKey: blurKey)
                CKSetSendPlaceholderBlur(layer, false)
            }
            guard finished else { return }
            self.applyDefaultGlass()
            self.setNeedsLayout()
            self.layoutIfNeeded()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        delegate?.messageEntryView(self, didMoveToWindow: window)
    }

    private func coverWidth(for width: CGFloat) -> CGFloat {
        max(0, width - 2 * horizontalMargin - CKGlassSendMenuButton.buttonSize.width - composerButtonGap)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let coverHeight = contentView.sizeThatFits(CGSize(width: coverWidth(for: size.width), height: size.height)).height
        return CGSize(width: size.width, height: size.height + coverHeight - entryHeight)
    }

    func liftControlsForTransition(includeTextPortal: Bool = true) {
        guard transitionControls == nil, let window else { return }
        let overlay = UIView(frame: window.bounds)
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true
        overlay.layer.zPosition = 1
        window.addSubview(overlay)
        if includeTextPortal {
            let viewport = UIView(frame: contentView.convert(contentView.bounds, to: overlay))
            viewport.clipsToBounds = true
            overlay.addSubview(viewport)
            let editor = contentView.textView
            if let portal = CKMakeTextPortal(editor, editor.convert(editor.bounds, to: viewport)) {
                contentView.transitionTextWidth = editor.bounds.width
                viewport.addSubview(portal)
                transitionTextViewport = viewport
                transitionTextPortal = portal
            }
        }
        for button in [plusButton as UIButton, glassSendButton] {
            let frame = button.convert(button.bounds, to: overlay)
            overlay.addSubview(button)
            button.frame = frame
        }
        transitionControls = overlay
    }

    func moveTransitionText(to destination: UIView) {
        guard let overlay = transitionControls, let viewport = transitionTextViewport,
              let portal = transitionTextPortal else { return }
        let editor = contentView.textView
        viewport.frame = destination.convert(destination.bounds, to: overlay)
        portal.frame = editor.convert(editor.bounds, to: viewport)
    }

    func restoreControlsAfterTransition() {
        guard let overlay = transitionControls else { return }
        inputButtonContainerView.addSubview(plusButton)
        contentClipView.addSubview(glassSendButton)
        transitionTextPortal?.setValue(false, forKey: "hidesSourceView")
        overlay.removeFromSuperview()
        contentView.transitionTextWidth = nil
        contentView.layoutIfNeeded()
        transitionControls = nil
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        inputButtonContainerView.frame = bounds
        let isEditingOnSheet = contentView.superview !== contentClipView
        let width = coverWidth(for: bounds.width)
        let height = isEditingOnSheet ? entryHeight
            : contentView.sizeThatFits(CGSize(width: width, height: bounds.height)).height
        let cover = CGRect(x: horizontalMargin + CKGlassSendMenuButton.buttonSize.width + composerButtonGap,
                           y: bounds.height - bottomCoverInset - height, width: width, height: height)
        contentClipView.frame = cover
        if !isEditingOnSheet { contentView.frame = contentClipView.bounds }
        let textView = contentView.textView
        let lineHeight = textView.font?.lineHeight ?? 0
        let textInsets = textView.textContainerInset
        let controlRowHeight = min(cover.height, max(entryHeight, lineHeight + textInsets.top + textInsets.bottom))
        let center = pixelAligned(cover.maxY - controlRowHeight / 2)
        if transitionControls == nil {
            configurePlusButtonFrame(oneLinePlaceHolderCenterY: center)
            _layoutSendButtonAndCharacterCount(withCoverFrame: cover, oneLinePlaceHolderCenterY: center)
        }
        let accessorySize = CKEntryViewButton.buttonSize
        let accessoryFrame = CGRect(x: cover.maxX - accessorySize.width - 10,
                                    y: center - accessorySize.height / 2,
                                    width: accessorySize.width, height: accessorySize.height)
        audioButton.frame = convert(accessoryFrame, to: contentClipView)
        dictationButton.frame = convert(accessoryFrame, to: contentClipView)
        let hintWidth = max(0, cover.width - 16 - (38 + 19 / 3) - 5)
        let hintSize = hintLabel.sizeThatFits(CGSize(width: hintWidth, height: .greatestFiniteMagnitude))
        hintLabel.frame = CGRect(x: 16, y: 0, width: hintWidth, height: max(40, hintSize.height + 20))
    }

    func configurePlusButtonFrame(oneLinePlaceHolderCenterY: CGFloat) {
        let size = CKGlassSendMenuButton.buttonSize
        plusButton.center = CGPoint(x: pixelAligned(horizontalMargin + size.width / 2), y: oneLinePlaceHolderCenterY)
        plusButton.bounds = CGRect(origin: .zero, size: size)
    }

    func _layoutSendButtonAndCharacterCount(withCoverFrame cover: CGRect, oneLinePlaceHolderCenterY center: CGFloat) {
        let size = CKGlassSendButton.buttonSize
        let coverSpace = CKGlassSendButton.coverSpace(displayScale: traitCollection.displayScale)
        let frame = CGRect(x: pixelAligned(cover.maxX - size.width - coverSpace),
                           y: pixelAligned(center - size.height / 2), width: size.width, height: size.height)
        glassSendButton.frame = convert(frame, to: contentClipView)
    }

    private func pixelAligned(_ value: CGFloat) -> CGFloat {
        let scale = window?.screen.scale ?? traitCollection.displayScale
        return scale > 0 ? (value * scale).rounded() / scale : value.rounded()
    }

    func updateSendButton() {
        setNeedsLayout()
        delegate?.messageEntryViewDidChange(self)
        let hasContent = !contentView.plainText.isEmpty || !contentView.attachmentIDs.isEmpty
        let stop = remoteRunning && !hasContent && !remoteSending
        glassSendButton.stopsGeneration = stop
        glassSendButton.isProcessing = remoteSending
        glassSendButton.isHidden = !hasContent && !stop && !remoteSending
        glassSendButton.isEnabled = (hasContent || stop) && !remoteSending
        glassSendButton.isUserInteractionEnabled = glassSendButton.isEnabled
#if DEBUG
        captureComposer(hasContent ? "typed" : "empty", in: self)
#endif
    }

    @objc func didSelectPlusButton(_ sender: UIButton) {
        delegate?.messageEntryView(self, didSelectPlusButton: sender)
    }

    @objc func plusButtonLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let button = gesture.view else { return }
        delegate?.messageEntryView(self, didLongPressPlusButton: button)
    }

    @objc func keyCommandSend(_ command: UIKeyCommand) {
        guard glassSendButton.isEnabled else { return }
        touchUpInsideSendButton(command)
    }

    @objc func touchUpInsideSendButton(_ sender: Any) {
        NotificationCenter.default.post(name: Notification.Name("CKMessageEntryViewSendButtonPressedNotification"), object: nil)
        delegate?.messageEntryViewSendButtonHit(self)
    }
}

final class ComposerRootController: UIViewController, CKMessageEntryViewDelegate, PHPickerViewControllerDelegate,
                                    UISheetPresentationControllerDelegate, UIImagePickerControllerDelegate,
                                    UINavigationControllerDelegate, UIDocumentPickerDelegate,
                                    UIDropInteractionDelegate {
    private let transcript = CKTranscriptCollectionViewController()
    private let container = CKMessageEntryViewContainerView()
    private let entryView = CKMessageEntryView()
    private lazy var sendMenuPresentation = CKSendMenuPresentation(presentingViewController: self,
                                                                    anchorView: entryView.plusButton)
    private lazy var entryHeightConstraint = entryView.heightAnchor.constraint(equalToConstant: 69)
    private lazy var compactComposerConstraints = [
        entryView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
        entryView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        entryHeightConstraint,
        keyboardAlignment
    ]
    private lazy var accessoryAnchors = [
        remoteAccessories.bottomAnchor.constraint(equalTo: entryView.contentClipView.topAnchor, constant: -composerButtonGap),
        remoteAccessories.leadingAnchor.constraint(equalTo: entryView.plusButton.leadingAnchor),
        remoteAccessories.trailingAnchor.constraint(equalTo: entryView.contentClipView.trailingAnchor)
    ]
    private lazy var keyboardAlignment = entryView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
    private var photoAlignment: NSLayoutConstraint?
    private var photoCompactHeight: CGFloat = 0
    private let photoCompactDetent = UISheetPresentationController.Detent.Identifier("keyboard")
    private var stagedPhotos: [(identifier: String, image: UIImage)] = []
    private var stagedPhotoArchive: [(identifier: String, image: UIImage)] = []
    private var stagedFiles: [DSHRemote.UploadAttachment] = []
    private var stagedFileArchive: [DSHRemote.UploadAttachment] = []
    private var uploadingAttachments = false {
        didSet {
            entryView.remoteSending = sendingRemotePrompt || uploadingAttachments
            entryView.updateSendButton()
        }
    }
    private var photoLoad: Task<Void, Never>?
    private var keyboardVisible = false
    var conversation = LocalConversation()
    var loadsLocalHistory = false
    var remoteThread: DSHTurns?
    var onCreateRemoteThread: ((String, [DSHRemote.UploadAttachment]) -> Void)?
    var draftText: String {
        get { entryView.contentView.plainText }
        set {
            let content = entryView.contentView
            content.textView.text = newValue
            content.textViewDidChange(content.textView)
        }
    }
    private weak var remoteTranscriptHost: UIViewController?
    private var sendingRemotePrompt = false {
        didSet {
            entryView.remoteSending = sendingRemotePrompt || uploadingAttachments
            entryView.updateSendButton()
        }
    }
    private let remoteAccessories = UIView()
    private let accessoryScroll = UIScrollView()
    private let accessoryRows = UIStackView()
    private var slashCommands: [DSHRemote.SlashEntry]?
    private var slashSkills: [DSHRemote.SlashEntry]?
    private var slashCatalogTask: Task<Void, Never>?
    private var slashQuery: String?
    private var commandPane: String?
    private var commandRunning = false
    private var goal: DSHRemote.Goal?
    private var commandStatus: String?
    private let expandComposerButton = UIButton(type: .system)
    private lazy var accessoryHeight = remoteAccessories.heightAnchor.constraint(equalToConstant: 2 * composerButtonGap)

    private var parityMessages: [ConversationMessage] = []
    private var seededMessages: [ConversationMessage] = []
    private let showsContextFixture = ProcessInfo.processInfo.arguments.contains("--fixture-context-message")
    private let showsParityFixture = ProcessInfo.processInfo.arguments.contains("--fixture-parity-message")
    private let showsTripleParityFixture = ProcessInfo.processInfo.arguments.contains("--fixture-parity-triple")
    private let appliesInsetLayoutInvalidation =
        !ProcessInfo.processInfo.arguments.contains("--disable-inset-layout-invalidation")
    private let seedsInsetHistory = ProcessInfo.processInfo.arguments.contains("--seed-inset-history")

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        addChild(transcript)
        transcript.view.backgroundColor = view.backgroundColor
        transcript.view.frame = view.bounds
        view.addSubview(transcript.view)
        transcript.didMove(toParent: self)
        if showsContextFixture {
            // Fixture-only timestamp matches the native 07 AX label ("3:14 PM").
            let fixtureTime = Calendar.current.date(bySettingHour: 15, minute: 14, second: 0, of: Date()) ?? Date()
            let message = ConversationMessage(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!,
                                              sender: .local, text: "hello from reference",
                                              sentAt: fixtureTime)
            transcript.showMessages([message])
        } else if showsTripleParityFixture {
            // Matched three-message start for a live three-to-four send trace.
            let times = [(7, 1), (8, 21), (8, 37)]
            parityMessages = times.map { hour, minute in
                let time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
                return ConversationMessage(id: UUID(), sender: .local, text: "tapback probe",
                                          sentAt: time)
            }
            transcript.showMessages(parityMessages)
        } else if showsParityFixture {
            // Fixture-only store so the controlled before/after comparison never
            // loads the real local conversation.
            // Controlled parity fixture: one native-shaped message and matching
            // 7:01 AM timestamp, used for matched insert/send comparisons.
            let parityTime = Calendar.current.date(bySettingHour: 7, minute: 1, second: 0, of: Date()) ?? Date()
            let message = ConversationMessage(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!,
                                              sender: .local, text: "tapback probe",
                                              sentAt: parityTime)
            parityMessages = [message]
            transcript.showMessages(parityMessages)
        } else if ProcessInfo.processInfo.arguments.contains("--trace-scroll-dynamics") {
            let now = Date()
            transcript.showMessages((0..<46).map { index in
                ConversationMessage(id: UUID(), sender: .peer,
                                    text: String(format: "Scroll fixture %02d", index),
                                    sentAt: now.addingTimeInterval(Double(index - 46)))
            })
        } else if seedsInsetHistory {
            // Deterministic populated store for the standalone A/B inset test.
            let texts = ["hello from reference", "first line\nsecond line\nthird line",
                         "fixture motion", "motion probe"]
            let count = ProcessInfo.processInfo.environment["COMPOSER_INSET_HISTORY_COUNT"]
                .flatMap(Int.init) ?? 46
            var seeded: [ConversationMessage] = []
            for index in 0..<max(0, count) {
                let text = texts[index % texts.count]
                let sentAt = Date(timeIntervalSince1970: 1_700_000_000 + Double(index) * 60)
                seeded.append(ConversationMessage(id: UUID(), sender: .local, text: text,
                                                  sentAt: sentAt))
            }
            seededMessages = seeded
            transcript.showMessages(seededMessages)
        } else if remoteThread == nil {
            do {
                if loadsLocalHistory {
                transcript.showMessages(try conversation.messages())
            }
            } catch {
                NSLog("Could not load local conversation: %@", error.localizedDescription)
            }
        }
        container.frame = view.bounds
        container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(container)
        transcript.entryView = entryView
        container.didLayout = { [weak self] in self?.updateTranscriptInsets() }
        entryView.delegate = self
        entryView.contentView.limitsVisibleLines = remoteThread != nil
        entryView.glassSendButton.usesNeutralColors = remoteThread != nil
        entryView.contentView.onAttachmentIDsChanged = { [weak self] identifiers in
            guard let self else { return }
            let removedPhotos = Set(self.stagedPhotos.map(\.identifier)).subtracting(identifiers)
            self.stagedPhotos = self.stagedPhotoArchive.filter { identifiers.contains($0.identifier) }
            self.stagedFiles = self.stagedFileArchive.filter { identifiers.contains($0.id) }
            if !removedPhotos.isEmpty {
                (self.presentedViewController as? PHPickerViewController)?.deselectAssets(withIdentifiers: Array(removedPhotos))
            }
        }
        sendMenuPresentation.didSelectExtension = { [weak self] identifier in
            guard let self else { return }
            if identifier.contains("FunCamera") {
                self.presentCameraPicker()
            } else if identifier.contains("PhotosMessagesApp") {
                self.presentPhotoPicker()
            } else if identifier.contains("DocumentsApp.Files") {
                self.presentFilePicker()
            }
        }
        entryView.translatesAutoresizingMaskIntoConstraints = false
        entryView.addInteraction(UIDropInteraction(delegate: self))
        entryView.contentView.textView.pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [
            UTType.image.identifier, UTType.fileURL.identifier, UTType.data.identifier, UTType.plainText.identifier
        ])
        container.addSubview(entryView)
        let keyboardGuide = view.keyboardLayoutGuide
        keyboardGuide.followsUndockedKeyboard = false
        keyboardGuide.followUndockedKeyboard(ofTypes: 28)
        keyboardGuide.ignoresSafeArea = true
        NSLayoutConstraint.activate(compactComposerConstraints)
        if let remoteThread {
            installRemoteAccessories()
            remoteThread.sendEntryView = entryView
            observeRemoteActivity()
            let host = UIHostingController(rootView: DSHTranscriptView(model: remoteThread))
            host.safeAreaRegions = .container
            remoteTranscriptHost = host
            host.view.translatesAutoresizingMaskIntoConstraints = false
            addChild(host)
            view.insertSubview(host.view, belowSubview: container)
            NSLayoutConstraint.activate([
                host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                host.view.topAnchor.constraint(equalTo: view.topAnchor),
                host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
            host.didMove(toParent: self)
            transcript.view.isHidden = true
        }
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyboardVisibilityWillChange(_:)),
                                                   name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if remoteThread != nil { refreshGoal() }
        updateTranscriptInsets()
#if DEBUG
        captureComposer("empty", in: entryView)
#endif
    }

    private func observeRemoteActivity() {
        guard let thread = remoteThread else { return }
        let running = withObservationTracking {
            thread.isRunning
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.observeRemoteActivity() }
        }
        if entryView.remoteRunning != running {
            entryView.remoteRunning = running
            entryView.updateSendButton()
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateEntryViewHeight()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sizeSlashAttachment()
        if !remoteAccessories.isHidden {
            let radius = goal != nil && commandPane == nil ? remoteAccessories.bounds.height / 2 : CKGlassSendMenuButton.buttonSize.height / 2
            CKSetContinuousCornerRadius(remoteAccessories, radius)
        }
        updateTranscriptInsets()
    }

    private func updateTranscriptInsets() {
        guard entryView.superview === container, entryView.frame.minY > 0, entryView.frame.height > 0 else { return }
        if let host = remoteTranscriptHost {
            let top = remoteAccessories.isHidden ? entryView.frame.minY : remoteAccessories.frame.minY
            let bottom = max(0, view.bounds.maxY - top - view.safeAreaInsets.bottom)
            if host.additionalSafeAreaInsets.bottom != bottom {
                host.additionalSafeAreaInsets.bottom = bottom
            }
            return
        }
        transcript.updateInsets(top: showsContextFixture ? 228.7 : view.safeAreaInsets.top,
                                bottom: max(0, view.bounds.maxY - entryView.frame.minY))
    }

    @objc private func keyboardVisibilityWillChange(_ notification: Notification) {
        guard let window = view.window,
              let endFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let frame = view.convert(endFrame, from: window.screen.coordinateSpace)
        let visible = notification.name == UIResponder.keyboardWillShowNotification &&
            frame.minY < view.bounds.maxY - view.safeAreaInsets.bottom
        let visibilityChanged = keyboardVisible != visible
        keyboardVisible = visible
        if visible,
           photoAlignment != nil,
           entryView.contentView.textView.isFirstResponder,
           let picker = presentedViewController as? PHPickerViewController,
           let sheet = picker.sheetPresentationController,
           sheet.selectedDetentIdentifier == photoCompactDetent {
            restoreComposerAlignment()
            let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0
            UIView.animate(withDuration: duration, delay: 0, options: .beginFromCurrentState) {
                picker.view.alpha = 0
            } completion: { _ in
                picker.dismiss(animated: false)
            }
        } else if !visibilityChanged {
            return
        }
        updateEntryViewHeight()
        // Commit the inset layout while UIKit's keyboard spring is active.
        entryView.layoutIfNeeded()
        container.layoutIfNeeded()
    }

    @objc private func keyboardWillChangeFrame(_: Notification) {
        updateEntryViewHeight()
        // Preserve the experimental invalidation for the seeded A/B fixture.
        if seedsInsetHistory && appliesInsetLayoutInvalidation { view.setNeedsLayout() }
    }

    private func updateEntryViewHeight() {
        guard entryView.superview === container else { return }
        let followsInput = keyboardVisible || photoAlignment != nil
        let inset = followsInput ? composerInputInset : composerRestingInset
        let minimumHeight = ceil(entryHeight) + inset
        entryView.horizontalMargin = inset
        entryView.bottomCoverInset = inset
        let height = entryView.sizeThatFits(CGSize(width: view.bounds.width, height: minimumHeight)).height
        entryHeightConstraint.constant = height
        view.keyboardLayoutGuide.keyboardDismissPadding = height
    }

    func messageEntryView(_ entry: CKMessageEntryView, didMoveToWindow window: UIWindow?) {}
    func messageEntryView(_ entry: CKMessageEntryView, didSelectPlusButton button: UIButton) {
        sendMenuPresentation.beginPresentation(keyboardVisible: keyboardVisible) {
#if DEBUG
            captureComposer("menu", in: entry)
#endif
        }
    }
    func messageEntryView(_ entry: CKMessageEntryView, didLongPressPlusButton button: UIView) {
        presentPhotoPicker()
    }

    private func presentPhotoPicker() {
        let entry = entryView
        guard presentedViewController == nil, let window = view.window else { return }
        let selector = NSSelectorFromString("sizeForInterfaceOrientation:inputDelegate:")
        guard let method = class_getClassMethod(NSClassFromString("UIKeyboard"), selector),
              let keyboardClass = NSClassFromString("UIKeyboard") else { return }
        let keyboardSize = unsafeBitCast(method_getImplementation(method),
            to: (@convention(c) (AnyClass, Selector, Int, AnyObject) -> CGSize).self)
        let measuredHeight = window.bounds.maxY - entry.convert(entry.bounds, to: window).maxY
        let height = keyboardVisible && measuredHeight > 0 ? measuredHeight :
            keyboardSize(keyboardClass, selector, window.windowScene?.interfaceOrientation.rawValue ?? 0,
                         entry.contentView.textView).height
        guard height > 0 else { return }
        let compactHeight = height - view.safeAreaInsets.bottom
        let compact = photoCompactDetent
        view.layoutIfNeeded()
        let alignment = window.bottomAnchor.constraint(equalTo: entry.bottomAnchor, constant: height)
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        // Preserve the measured limit if Photos has not loaded its sharing settings.
        configuration.selectionLimit = 50
        let limitSelector = NSSelectorFromString("maxMessagesAssetLimit")
        if let settingsClass = NSClassFromString("PXSharingSettings") as? NSObject.Type,
           let settings = settingsClass.perform(NSSelectorFromString("sharedInstance"))?
            .takeUnretainedValue() as? NSObject,
           let implementation = settings.method(for: limitSelector) {
            let attachmentLimit = unsafeBitCast(implementation,
                to: (@convention(c) (AnyObject, Selector) -> Int).self)
            configuration.selectionLimit = attachmentLimit(settings, limitSelector)
        }
        configuration.selection = .ordered
        configuration.preselectedAssetIdentifiers = stagedPhotos.map(\.identifier)
        if #available(iOS 27.3, *) {
            configuration.primaryButtonType = .done
            configuration.secondaryButtonType = .hidden
        }
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        picker.modalPresentationStyle = .pageSheet
        if let sheet = picker.sheetPresentationController {
            sheet.detents = [.custom(identifier: compact) { _ in compactHeight }, .large()]
            sheet.selectedDetentIdentifier = compact
            sheet.largestUndimmedDetentIdentifier = compact
            sheet.prefersGrabberVisible = true
            sheet.delegate = self
        }
        keyboardAlignment.isActive = false
        photoAlignment = alignment
        photoCompactHeight = height
        alignment.isActive = true
        updateEntryViewHeight()
        // Messages uses UIKeyboardOrderInOutAnimatedDuration and curve 103.
        UIView.animate(withDuration: 0.3833, delay: 0,
                       options: UIView.AnimationOptions(rawValue: 103 << 16)) {
            window.layoutIfNeeded()
        }
        view.endEditing(true)
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        if !results.isEmpty {
            photoLoad?.cancel()
            uploadingAttachments = true
            photoLoad = Task { [weak self] in
                defer { self?.uploadingAttachments = false }
                var photos: [(identifier: String, image: UIImage)] = []
                for result in results {
                    guard !Task.isCancelled else { return }
                    guard let identifier = result.assetIdentifier else { continue }
                    if let existing = self?.stagedPhotos.first(where: { $0.identifier == identifier }) {
                        photos.append(existing)
                        continue
                    }
                    guard result.itemProvider.canLoadObject(ofClass: UIImage.self) else { continue }
                    let image = await withCheckedContinuation { continuation in
                        result.itemProvider.loadObject(ofClass: UIImage.self) { image, _ in
                            continuation.resume(returning: image as? UIImage)
                        }
                    }
                    if let image { photos.append((identifier, image)) }
                }
                guard let self, !Task.isCancelled, !photos.isEmpty else { return }
                self.stagedPhotos = photos
                self.refreshStagedShelf()
            }
        }
        picker.dismiss(animated: true) { [weak self] in self?.restoreComposerAlignment() }
    }

    private func presentCameraPicker() {
        let presenter = presentedViewController ?? self
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            let alert = UIAlertController(title: "Camera Unavailable", message: "This device does not have a camera available.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            presenter.present(alert, animated: true)
            return
        }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    private func presentFilePicker() {
        let presenter = presentedViewController ?? self
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let image = info[.originalImage] as? UIImage else { return }
        stagedPhotos.append((identifier: "camera-\(UUID().uuidString)", image: image))
        refreshStagedShelf()
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        stageDroppedOrPickedURLs(urls)
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
        session.hasItemsConforming(toTypeIdentifiers: [UTType.image.identifier, UTType.fileURL.identifier, UTType.item.identifier])
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
        UIDropProposal(operation: .copy)
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
        uploadingAttachments = true
        let providers = session.items.map(\.itemProvider)
        Task { [weak self] in
            var loadedPhotos: [(identifier: String, image: UIImage)] = []
            var loadedFiles: [DSHRemote.UploadAttachment] = []
            for provider in providers {
                if provider.canLoadObject(ofClass: UIImage.self) {
                    let image = await withCheckedContinuation { continuation in
                        provider.loadObject(ofClass: UIImage.self) { obj, _ in
                            continuation.resume(returning: obj as? UIImage)
                        }
                    }
                    if let image {
                        loadedPhotos.append((identifier: "drop-\(UUID().uuidString)", image: image))
                        continue
                    }
                }
                if let typeID = provider.registeredTypeIdentifiers.first {
                    let file: (name: String, data: Data, mime: String, isImage: Bool)? = await withCheckedContinuation { continuation in
                        provider.loadFileRepresentation(forTypeIdentifier: typeID) { url, _ in
                            guard let url, let data = try? Data(contentsOf: url) else {
                                continuation.resume(returning: nil)
                                return
                            }
                            let utType = UTType(filenameExtension: url.pathExtension) ?? UTType(typeID)
                            let mime = utType?.preferredMIMEType ?? "application/octet-stream"
                            let isImg = utType?.conforms(to: .image) == true
                            continuation.resume(returning: (url.lastPathComponent, data, mime, isImg))
                        }
                    }
                    if let file {
                        if file.isImage, let image = UIImage(data: file.data) {
                            loadedPhotos.append((identifier: "drop-\(UUID().uuidString)", image: image))
                        } else {
                            loadedFiles.append(DSHRemote.UploadAttachment(
                                id: "drop-\(UUID().uuidString)",
                                name: file.name,
                                mimeType: file.mime,
                                data: file.data,
                                isImage: false
                            ))
                        }
                    }
                }
            }
            guard let self else { return }
            self.stagedPhotos.append(contentsOf: loadedPhotos)
            self.stagedFiles.append(contentsOf: loadedFiles)
            self.uploadingAttachments = false
            self.refreshStagedShelf()
        }
    }

    override func paste(itemProviders: [NSItemProvider]) {
        guard !itemProviders.isEmpty else { return }
        uploadingAttachments = true
        Task { [weak self] in
            var loadedPhotos: [(identifier: String, image: UIImage)] = []
            var loadedFiles: [DSHRemote.UploadAttachment] = []
            for provider in itemProviders {
                if provider.canLoadObject(ofClass: UIImage.self) {
                    let image = await withCheckedContinuation { continuation in
                        provider.loadObject(ofClass: UIImage.self) { obj, _ in
                            continuation.resume(returning: obj as? UIImage)
                        }
                    }
                    if let image {
                        loadedPhotos.append((identifier: "paste-\(UUID().uuidString)", image: image))
                        continue
                    }
                }
                if let typeID = provider.registeredTypeIdentifiers.first,
                   typeID != UTType.plainText.identifier, typeID != UTType.utf8PlainText.identifier {
                    let file: (name: String, data: Data, mime: String)? = await withCheckedContinuation { continuation in
                        provider.loadFileRepresentation(forTypeIdentifier: typeID) { url, _ in
                            guard let url, let data = try? Data(contentsOf: url) else {
                                continuation.resume(returning: nil)
                                return
                            }
                            let utType = UTType(filenameExtension: url.pathExtension) ?? UTType(typeID)
                            continuation.resume(returning: (url.lastPathComponent, data, utType?.preferredMIMEType ?? "application/octet-stream"))
                        }
                    }
                    if let file {
                        loadedFiles.append(DSHRemote.UploadAttachment(
                            id: "paste-\(UUID().uuidString)",
                            name: file.name,
                            mimeType: file.mime,
                            data: file.data,
                            isImage: false
                        ))
                    }
                }
            }
            guard let self else { return }
            self.stagedPhotos.append(contentsOf: loadedPhotos)
            self.stagedFiles.append(contentsOf: loadedFiles)
            self.uploadingAttachments = false
            self.refreshStagedShelf()
        }
    }

    private func stageDroppedOrPickedURLs(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        uploadingAttachments = true
        Task { [weak self] in
            var loadedPhotos: [(identifier: String, image: UIImage)] = []
            var loadedFiles: [DSHRemote.UploadAttachment] = []
            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else { continue }
                let type = UTType(filenameExtension: url.pathExtension)
                let mimeType = type?.preferredMIMEType ?? "application/octet-stream"
                let isImage = type?.conforms(to: .image) == true
                if isImage, let image = UIImage(data: data) {
                    loadedPhotos.append((identifier: "file-\(UUID().uuidString)", image: image))
                } else {
                    loadedFiles.append(DSHRemote.UploadAttachment(
                        id: "file-\(UUID().uuidString)",
                        name: url.lastPathComponent,
                        mimeType: mimeType,
                        data: data,
                        isImage: false
                    ))
                }
            }
            guard let self else { return }
            self.stagedPhotos.append(contentsOf: loadedPhotos)
            self.stagedFiles.append(contentsOf: loadedFiles)
            self.uploadingAttachments = false
            self.refreshStagedShelf()
        }
    }

    private func refreshStagedShelf() {
        let content = entryView.contentView
        let archived = Set(stagedFileArchive.map(\.id))
        stagedFileArchive.append(contentsOf: stagedFiles.filter { !archived.contains($0.id) })
        let archivedPhotos = Set(stagedPhotoArchive.map(\.identifier))
        stagedPhotoArchive.append(contentsOf: stagedPhotos.filter { !archivedPhotos.contains($0.identifier) })
        content.synchronizeAttachments(files: stagedFiles, photos: stagedPhotos)
        entryView.updateSendButton()
        updateEntryViewHeight()
    }

    func presentationControllerWillDismiss(_ presentationController: UIPresentationController) {
        guard presentationController.presentedViewController is PHPickerViewController,
              photoAlignment != nil,
              let coordinator = presentationController.presentedViewController.transitionCoordinator else { return }
        if coordinator.isInteractive {
            coordinator.notifyWhenInteractionChanges { [weak self] context in
                if !context.isCancelled { self?.animatePhotoComposerRestoration() }
            }
        } else {
            animatePhotoComposerRestoration()
        }
    }

    private func animatePhotoComposerRestoration() {
        guard photoAlignment != nil, let window = view.window else { return }
        restoreComposerAlignment()
        UIView.animate(withDuration: 0.3833, delay: 0,
                       options: UIView.AnimationOptions(rawValue: 103 << 16).union(.beginFromCurrentState)) {
            window.layoutIfNeeded()
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        if presentationController.presentedViewController is PHPickerViewController {
            restoreComposerAlignment()
        }
    }

    @objc(_sheetPresentationControllerDidInvalidateCurrentPresentedViewFrame:)
    func photoSheetFrameDidChange(_ sheet: UISheetPresentationController) {
        guard let alignment = photoAlignment, let window = view.window,
              sheet.presentedViewController is PHPickerViewController,
              traitCollection.verticalSizeClass != .compact else { return }
        let selector = NSSelectorFromString("_currentPresentedViewFrame")
        guard let implementation = sheet.method(for: selector) else { return }
        let currentFrame = unsafeBitCast(implementation,
            to: (@convention(c) (AnyObject, Selector) -> CGRect).self)
        let height = window.bounds.height - currentFrame(sheet, selector).minY
        guard height > 0, height <= photoCompactHeight,
              abs(height - alignment.constant) >= 0.001 else { return }
        alignment.constant = height
        window.layoutIfNeeded()
    }

    private func restoreComposerAlignment() {
        photoAlignment?.isActive = false
        photoAlignment = nil
        keyboardAlignment.isActive = true
        updateEntryViewHeight()
        view.setNeedsLayout()
    }

    func messageEntryViewDidChange(_ entry: CKMessageEntryView) {
        updateExpandComposerVisibility()
        updateSlashAttachment()
        view.setNeedsLayout()
    }

    private func updateSlashAttachment() {
        guard let thread = remoteThread else { return }
        let editor = entryView.contentView.textView
        let text = editor.text ?? ""
        let query = editor.isFirstResponder && text.hasPrefix("/") && !text.contains(where: \.isWhitespace)
            ? String(text.dropFirst()) : nil
        guard query != slashQuery else { return }
        if query == nil, commandPane != nil { return }
        if query == nil, goal != nil { renderGoalAccessory(); return }
        commandPane = nil
        slashQuery = query
        remoteAccessories.isHidden = query == nil
        if query == nil {
            accessoryHeight.constant = 2 * composerButtonGap
            return
        }

        if (slashCommands == nil || slashSkills == nil), slashCatalogTask == nil {
            slashCatalogTask = Task { [weak self] in
                async let commands = try? thread.remote.slashCommands(sessionID: thread.sessionID)
                async let skills = try? thread.remote.slashSkills(sessionID: thread.sessionID)
                let catalog = await (commands, skills)
                guard let self else { return }
                if let commands = catalog.0 { slashCommands = commands }
                if let skills = catalog.1 { slashSkills = skills }
                slashCatalogTask = nil
                if slashQuery != nil { renderSlashAttachment() }
            }
        }
        renderSlashAttachment()
    }

    private func renderSlashAttachment() {
        guard let query = slashQuery else { return }
        for row in accessoryRows.arrangedSubviews { row.removeFromSuperview() }

        let directCommands = Set(["compact", "clear", "pause", "resume", "export"])
        let paneCommands = Set(["goal", "plan", "permission", "permissions"])
        let permissionOptions: [(title: String, value: String, subtitle: String)] = [
            ("Read Only", "read-only", "Read files without modifying the workspace"),
            ("Workspace Write", "workspace-write", "Edit files inside the workspace"),
            ("Full Access", "full-access", "Unrestricted workspace and system access")
        ]
        if !query.isEmpty && ("permissions".hasPrefix(query.lowercased()) || "permission".hasPrefix(query.lowercased())) {
            for option in permissionOptions {
                let entry = DSHRemote.SlashEntry(name: option.title, description: option.subtitle)
                let action = UIAction { [weak self] _ in
                    guard let self else { return }
                    let editor = self.entryView.contentView.textView
                    editor.text = ""
                    self.slashQuery = nil
                    self.entryView.contentView.textViewDidChange(editor)
                    self.showCommandPane("permission")
                    self.runCommand("/permission \(option.value)")
                }
                accessoryRows.addArrangedSubview(makeSlashRow(entry, isSkill: false, action: action))
            }
            sizeSlashAttachment()
            view.layoutIfNeeded()
            accessoryScroll.setContentOffset(.zero, animated: false)
            return
        }
        let commands = slashCommands ?? []
        let addCommands = ["goal", "plan", "feedback"]
        let commandNames = Set(commands.map(\.name))
        let groups = [
            ("Add", commands.filter { addCommands.contains($0.name) }),
            ("Commands", commands.filter { !addCommands.contains($0.name) }),
            ("Skills", (slashSkills ?? []).filter { !commandNames.contains($0.name) })
        ]
        for (group, entries) in groups {
            let isSkill = group == "Skills"
            for entry in entries where query.isEmpty || entry.name.localizedCaseInsensitiveContains(query)
                || entry.description.localizedCaseInsensitiveContains(query) {
                let action = UIAction { [weak self] _ in
                    guard let self else { return }
                    if paneCommands.contains(entry.name) || directCommands.contains(entry.name) {
                        let editor = entryView.contentView.textView
                        editor.text = ""
                        slashQuery = nil
                        entryView.contentView.textViewDidChange(editor)
                        showCommandPane(entry.name == "permissions" ? "permission" : entry.name)
                        if directCommands.contains(entry.name) { runCommand("/\(entry.name)") }
                        return
                    }
                    let editor = entryView.contentView.textView
                    editor.text = "/\(entry.name) "
                    editor.selectedRange = NSRange(location: editor.text.utf16.count, length: 0)
                    entryView.contentView.textViewDidChange(editor)
                }
                accessoryRows.addArrangedSubview(makeSlashRow(entry, isSkill: isSkill, action: action))
            }
        }
        if accessoryRows.arrangedSubviews.isEmpty {
            let status = UILabel()
            status.font = .preferredFont(forTextStyle: .footnote)
            status.textColor = .secondaryLabel
            status.text = slashCatalogTask != nil ? "Loading DSH commands…"
                : slashCommands == nil && slashSkills == nil ? "DSH commands unavailable" : "No matches"
            accessoryRows.addArrangedSubview(status)
        }
        sizeSlashAttachment()
        view.layoutIfNeeded()
        accessoryScroll.setContentOffset(.zero, animated: false)
    }

    private func makeSlashRow(_ entry: DSHRemote.SlashEntry, isSkill: Bool, action: UIAction) -> UIButton {
        let symbols = [
            "goal": "target", "plan": "list.bullet", "feedback": "paperplane",
            "pause": "pause.circle", "resume": "play.circle", "clear": "trash", "close": "xmark",
            "compact": "arrow.down.right.and.arrow.up.left", "permission": "shield",
            "model": "cpu", "export": "square.and.arrow.down", "file": "paperclip"
        ]
        let symbol = isSkill ? "atom" : symbols[entry.name] ?? "terminal"
        let icon = UIImageView(image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(textStyle: .body)))
        icon.tintColor = .secondaryLabel
        icon.contentMode = .scaleAspectFit

        let title = UILabel()
        title.font = .preferredFont(forTextStyle: .body)
        title.adjustsFontForContentSizeCategory = true
        title.text = isSkill ? entry.name : entry.name.capitalized
        let subtitle = UILabel()
        subtitle.font = .preferredFont(forTextStyle: .footnote)
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.textColor = .secondaryLabel
        subtitle.text = entry.description
        let type = UILabel()
        type.font = .preferredFont(forTextStyle: .footnote)
        type.adjustsFontForContentSizeCategory = true
        type.textColor = .secondaryLabel
        type.text = isSkill ? "Skill" : "Command"
        type.setContentCompressionResistancePriority(.required, for: .horizontal)
        type.setContentHuggingPriority(.required, for: .horizontal)

        let heading = UIStackView(arrangedSubviews: [title, type])
        heading.alignment = .firstBaseline
        heading.spacing = 8
        let labels = UIStackView(arrangedSubviews: [heading, subtitle])
        labels.axis = .vertical
        labels.spacing = 2
        let content = UIStackView(arrangedSubviews: [icon, labels])
        content.alignment = .top
        content.spacing = composerButtonGap
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        let row = UIButton(type: .system, primaryAction: action)
        row.accessibilityLabel = title.text
        row.accessibilityValue = [subtitle.text, type.text].compactMap { $0 }.joined(separator: ", ")
        row.addSubview(content)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalTo: icon.heightAnchor),
            icon.widthAnchor.constraint(equalTo: title.heightAnchor),
            content.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            content.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            content.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8)
        ])
        return row
    }

    private func showCommandPane(_ name: String) {
        commandPane = name
        commandStatus = nil
        if name == "goal" {
            goal = nil
            refreshGoal()
        }
        renderCommandPane()
    }

    private func refreshGoal() {
        guard let thread = remoteThread else { return }
        Task {
            do {
                let current = try await thread.remote.currentGoal(sessionID: thread.sessionID)
                goal = current
            } catch {
                guard commandPane == "goal" else { return }
                commandStatus = error.localizedDescription
            }
            if commandPane != nil { renderCommandPane() }
            else if goal != nil { renderGoalAccessory() }
        }
    }

    private func renderGoalAccessory() {
        guard let goal else { return }
        for row in accessoryRows.arrangedSubviews { row.removeFromSuperview() }
        remoteAccessories.isHidden = false
        let icon = UIImageView(image: UIImage(systemName: "target", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)))
        icon.tintColor = .secondaryLabel
        icon.contentMode = .scaleAspectFit
        icon.widthAnchor.constraint(equalToConstant: 16).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 16).isActive = true
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.text = "\(goal.phase == "active" ? "Pursuing" : goal.phase.capitalized) · \(goal.objective)"
        let row = UIStackView(arrangedSubviews: [icon, label])
        row.alignment = .center
        row.spacing = 4
        for (symbol, title, action) in [
            ("pencil", "Edit Goal", { [weak self] in self?.editGoal() }),
            (goal.phase == "active" ? "pause" : "play", "Pause or Resume Goal", { [weak self] in
                self?.setGoalPaused(goal.phase == "active", goal: goal)
            }),
            ("trash", "Clear Goal", { [weak self] in self?.clearGoal() })
        ] {
            let button = UIButton(type: .system, primaryAction: UIAction { _ in action() })
            var configuration = UIButton.Configuration.plain()
            configuration.buttonSize = .mini
            configuration.image = UIImage(systemName: symbol)
            configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
            configuration.contentInsets = .zero
            button.configuration = configuration
            button.widthAnchor.constraint(equalToConstant: 24).isActive = true
            button.heightAnchor.constraint(equalToConstant: 24).isActive = true
            button.tintColor = .secondaryLabel
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
            button.accessibilityLabel = title
            row.addArrangedSubview(button)
        }
        accessoryRows.addArrangedSubview(row)
        sizeSlashAttachment()
    }

    private func renderCommandPane() {
        guard let pane = commandPane else { return }
        for row in accessoryRows.arrangedSubviews { row.removeFromSuperview() }
        remoteAccessories.isHidden = false
        if commandRunning {
            let status = UILabel()
            status.font = .preferredFont(forTextStyle: .footnote)
            status.text = pane == "compact" ? "Compacting history…" : "Running /\(pane)…"
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            let row = UIStackView(arrangedSubviews: [spinner, status])
            row.spacing = composerButtonGap
            accessoryRows.addArrangedSubview(row)
        } else {
            if let commandStatus {
                let label = UILabel()
                label.font = .preferredFont(forTextStyle: .footnote)
                label.numberOfLines = 3
                label.text = commandStatus
                accessoryRows.addArrangedSubview(label)
            }
            func add(_ name: String, _ description: String, action: @escaping () -> Void) {
                accessoryRows.addArrangedSubview(makeSlashRow(.init(name: name, description: description),
                    isSkill: false, action: UIAction { _ in action() }))
            }
            switch pane {
            case "permission":
                add("Read Only", "Read files without modifying the workspace") { [weak self] in
                    self?.runCommand("/permission read-only")
                }
                add("Workspace Write", "Edit files inside the workspace") { [weak self] in
                    self?.runCommand("/permission workspace-write")
                }
                add("Full Access", "Unrestricted workspace and system access") { [weak self] in
                    self?.runCommand("/permission full-access")
                }
            case "goal":
                add("goal", goal.map { "\($0.phase.capitalized) · \($0.objective)" } ?? "Set an objective") { [weak self] in
                    self?.editGoal()
                }
                if let goal, goal.phase != "complete" {
                    let action = goal.phase == "active" ? "pause" : "resume"
                    add(action, "\(action.capitalized) this goal") { [weak self] in self?.setGoalPaused(action == "pause", goal: goal) }
                }
                if goal != nil {
                    add("clear", "Remove this goal") { [weak self] in self?.clearGoal() }
                }
            case "plan":
                add("plan", "Enter plan mode") { [weak self] in self?.runCommand("/plan") }
                add("stop", "Leave plan mode") { [weak self] in self?.runCommand("/plan off") }
            default:
                break
            }
            add("close", "Dismiss this pane") { [weak self] in
                guard let self else { return }
                commandPane = nil
                remoteAccessories.isHidden = true
                accessoryHeight.constant = 2 * composerButtonGap
                if goal != nil { renderGoalAccessory() }
            }
        }
        sizeSlashAttachment()
        view.layoutIfNeeded()
    }

    private func setGoalPaused(_ paused: Bool, goal: DSHRemote.Goal) {
        guard let thread = remoteThread, !commandRunning else { return }
        commandRunning = true
        Task {
            defer { commandRunning = false }
            do {
                try await thread.remote.setGoalPaused(paused, goal: goal, sessionID: thread.sessionID)
                self.goal = try await thread.remote.currentGoal(sessionID: thread.sessionID)
                if commandPane == "goal" { renderCommandPane() }
                else if self.goal != nil { renderGoalAccessory() }
            } catch {
                let alert = UIAlertController(title: "Couldn’t Update Goal", message: error.localizedDescription, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .cancel))
                if view.window != nil { present(alert, animated: true) }
                refreshGoal()
            }
        }
    }

    private func clearGoal() {
        guard let goal, let thread = remoteThread, !commandRunning else { return }
        commandRunning = true
        commandStatus = nil
        renderCommandPane()
        Task { [self] in
            do {
                try await thread.remote.clearGoal(goal, sessionID: thread.sessionID)
                self.goal = nil
                self.commandStatus = "Goal cleared."
            } catch {
                self.commandStatus = error.localizedDescription
                if self.commandPane == nil, self.view.window != nil {
                    let alert = UIAlertController(title: "Couldn’t Clear Goal", message: error.localizedDescription, preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .cancel))
                    self.present(alert, animated: true)
                }
            }
            self.commandRunning = false
            if self.commandPane != nil { self.renderCommandPane() }
            else if self.goal == nil { self.remoteAccessories.isHidden = true }
            self.refreshGoal()
        }
    }

    private func editGoal() {
        guard let thread = remoteThread else { return }
        let current = goal
        let editor = UIHostingController(rootView: DSHGoalEditor(objective: current?.objective ?? "") { [weak self] objective in
            try await thread.remote.saveGoal(objective, replacing: current, sessionID: thread.sessionID)
            guard let self else { return }
            commandStatus = nil
            refreshGoal()
            dismiss(animated: true)
        })
        editor.modalPresentationStyle = .pageSheet
        editor.sheetPresentationController?.detents = [.medium(), .large()]
        present(editor, animated: true)
    }

    private func runCommand(_ line: String, onSuccess: (() -> Void)? = nil) {
        guard let thread = remoteThread, !commandRunning else { return }
        commandRunning = true
        commandStatus = nil
        renderCommandPane()
        Task {
            do {
                commandStatus = try await thread.remote.executeCommand(line, sessionID: thread.sessionID) ?? "Completed"
                onSuccess?()
            } catch {
                commandStatus = error.localizedDescription
            }
            commandRunning = false
            renderCommandPane()
            if commandPane == "goal" { refreshGoal() }
        }
    }

    private func sizeSlashAttachment() {
        guard !remoteAccessories.isHidden else { return }
        let width = max(1, entryView.bounds.width - 2 * entryView.horizontalMargin - 2 * composerButtonGap)
        let visibleRowsHeight = accessoryRows.arrangedSubviews.prefix(3).reduce(CGFloat.zero) { height, row in
            height + row.systemLayoutSizeFitting(CGSize(width: width, height: 0),
                withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        }
        let clearance = entryView.convert(entryView.contentClipView.frame, to: view).minY - view.safeAreaInsets.top
        accessoryHeight.constant = min(visibleRowsHeight + 2 * composerButtonGap,
                                       max(2 * composerButtonGap, clearance - composerButtonGap))
    }

    private func updateExpandComposerVisibility() {
        let content = entryView.contentView
        expandComposerButton.isHidden = !content.textView.isFirstResponder || !content.needsFullscreenEditor
    }

    private func installRemoteAccessories() {
        configureComposerCornerButton(expandComposerButton, symbol: "arrow.up.left.and.arrow.down.right")
        expandComposerButton.accessibilityLabel = "Expand composer"
        expandComposerButton.translatesAutoresizingMaskIntoConstraints = false
        expandComposerButton.isHidden = true
        expandComposerButton.addAction(UIAction { [weak self] _ in self?.presentFullscreenComposer() }, for: .touchUpInside)
        entryView.contentClipView.addSubview(expandComposerButton)
        NSLayoutConstraint.activate([
            expandComposerButton.topAnchor.constraint(equalTo: entryView.contentClipView.topAnchor),
            expandComposerButton.trailingAnchor.constraint(equalTo: entryView.contentClipView.trailingAnchor),
            expandComposerButton.widthAnchor.constraint(equalToConstant: 44),
            expandComposerButton.heightAnchor.constraint(equalToConstant: 44)
        ])

        remoteAccessories._background = _Glass(.regular.adaptive(true), smoothness: 12).flexible(true)
        CKSetContinuousCornerRadius(remoteAccessories, CKGlassSendMenuButton.buttonSize.height / 2)
        remoteAccessories.isHidden = true
        remoteAccessories.translatesAutoresizingMaskIntoConstraints = false
        accessoryScroll.translatesAutoresizingMaskIntoConstraints = false
        accessoryScroll.keyboardDismissMode = .none
        accessoryScroll.contentInsetAdjustmentBehavior = .never
        accessoryRows.axis = .vertical
        accessoryRows.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(remoteAccessories)
        remoteAccessories.addSubview(accessoryScroll)
        accessoryScroll.addSubview(accessoryRows)
        NSLayoutConstraint.activate(accessoryAnchors + [
            accessoryHeight,
            accessoryScroll.topAnchor.constraint(equalTo: remoteAccessories.topAnchor, constant: composerButtonGap),
            accessoryScroll.bottomAnchor.constraint(equalTo: remoteAccessories.bottomAnchor, constant: -composerButtonGap),
            accessoryScroll.leadingAnchor.constraint(equalTo: remoteAccessories.leadingAnchor),
            accessoryScroll.trailingAnchor.constraint(equalTo: remoteAccessories.trailingAnchor),
            accessoryRows.topAnchor.constraint(equalTo: accessoryScroll.contentLayoutGuide.topAnchor),
            accessoryRows.bottomAnchor.constraint(equalTo: accessoryScroll.contentLayoutGuide.bottomAnchor),
            accessoryRows.leadingAnchor.constraint(equalTo: accessoryScroll.frameLayoutGuide.leadingAnchor, constant: composerButtonGap),
            accessoryRows.trailingAnchor.constraint(equalTo: accessoryScroll.frameLayoutGuide.trailingAnchor, constant: -composerButtonGap),
            accessoryScroll.contentLayoutGuide.widthAnchor.constraint(equalTo: accessoryScroll.frameLayoutGuide.widthAnchor)
        ])
    }

    private func presentFullscreenComposer() {
        guard presentedViewController == nil else { return }
        let glass = entryView.contentClipView
        // UIKit needs a source in the presenting hierarchy while the editor moves to the sheet.
        let transitionSource = CKMessageEntryClipView(frame: glass.convert(glass.bounds, to: view))
        transitionSource._background = _Glass(.regular.adaptive(true), smoothness: 12).flexible(true)
        transitionSource.clipsToBounds = true
        CKSetContinuousCornerRadius(transitionSource, glass.layer.cornerRadius)
        transitionSource.isUserInteractionEnabled = false
        transitionSource.accessibilityElementsHidden = true
        let draft = entryView.contentView.textView
        view.addSubview(transitionSource)
        entryView.liftControlsForTransition()
        draft.resignFirstResponder()
        updateSlashAttachment()
        expandComposerButton.isHidden = true
        NSLayoutConstraint.deactivate(accessoryAnchors)
        NSLayoutConstraint.deactivate(compactComposerConstraints)
        let sheet = DSHComposerSheet(composer: entryView, showBalloon: { [weak self] in
            guard let self else { return }
            messageEntryView(entryView, didSelectPlusButton: entryView.plusButton)
        }) { [weak self] send in
            transitionSource.removeFromSuperview()
            guard let self else { return }
            entryView.contentView.translatesAutoresizingMaskIntoConstraints = true
            entryView.contentClipView.insertSubview(entryView.contentView, at: 0)
            entryView.applyDefaultGlass()
            entryView.sendSubviewToBack(entryView.inputButtonContainerView)
            entryView.contentView.limitsVisibleLines = true
            entryView.delegate = self
            container.addSubview(entryView)
            NSLayoutConstraint.activate(compactComposerConstraints + accessoryAnchors)
            updateEntryViewHeight()
            entryView.updateSendButton()
            view.layoutIfNeeded()
            if send {
                messageEntryViewSendButtonHit(entryView)
            } else if !draft.text.isEmpty {
                draft.becomeFirstResponder()
            }
        }
        let zoom = UIViewController.Transition.ZoomOptions()
        zoom.alignmentRectProvider = { [weak editor = entryView.contentView] context in
            guard let editor, let destination = context.zoomedViewController.viewIfLoaded,
                  editor.isDescendant(of: destination) else { return nil }
            return editor.convert(editor.bounds, to: destination)
        }
        sheet.preferredTransition = .zoom(options: zoom) { [weak self, weak transitionSource] _ in
            guard let self, let transitionSource else { return transitionSource }
            let previousLimits = self.entryView.contentView.limitsVisibleLines
            self.entryView.contentView.limitsVisibleLines = true
            let measured = self.entryView.contentView.sizeThatFits(
                CGSize(width: transitionSource.bounds.width, height: self.view.bounds.height)
            ).height
            self.entryView.contentView.limitsVisibleLines = previousLimits
            let bottomY = transitionSource.frame.maxY
            transitionSource.frame = CGRect(
                x: transitionSource.frame.minX,
                y: bottomY - measured,
                width: transitionSource.frame.width,
                height: measured
            )
            return transitionSource
        }
        present(sheet, animated: true) { [weak self] in
            self?.entryView.restoreControlsAfterTransition()
        }
    }

    func messageEntryViewSendButtonHit(_ entry: CKMessageEntryView) {
        let textView = entry.contentView.textView
        if entry.glassSendButton.stopsGeneration, let thread = remoteThread {
            Task { [weak self] in
                do { try await thread.remote.cancel(sessionID: thread.sessionID) }
                catch {
                    let failure = UIAlertController(title: "Couldn't Stop", message: error.localizedDescription, preferredStyle: .alert)
                    failure.addAction(UIAlertAction(title: "OK", style: .cancel))
                    self?.present(failure, animated: true)
                }
            }
            return
        }
        let text = entry.contentView.plainText
        guard !text.isEmpty || !stagedPhotos.isEmpty || !stagedFiles.isEmpty else { return }
        let pendingPhotos = stagedPhotos
        let pendingFiles = stagedFiles
        let content = entry.contentView
        let sendSource = content.convert(content.bounds, to: nil)
            .offsetBy(dx: 0, dy: -content.contentOffset.y)
        let clearsMultilineComposer = content.bounds.height > entryHeight
        let previousEntryHeight = entryHeightConstraint.constant
        func finishSend() {
            stagedPhotos.removeAll()
            stagedFiles.removeAll()
            stagedFileArchive.removeAll()
            stagedPhotoArchive.removeAll()
            textView.text = ""
            content.textViewDidChange(textView)
            view.setNeedsLayout()
            if clearsMultilineComposer {
                // ChatKit's send-start callback uses this spring to lay out the cleared entry.
                let timing = UISpringTimingParameters(mass: 2, stiffness: 447, damping: 49, initialVelocity: .zero)
                let animator = UIViewPropertyAnimator(duration: 0.63636, timingParameters: timing)
                animator.addAnimations { self.view.layoutIfNeeded() }
                animator.startAnimation()
            } else if entryHeightConstraint.constant != previousEntryHeight || UIView.inheritedAnimationDuration > 0 {
                view.layoutIfNeeded()
            } else {
                updateTranscriptInsets()
            }
        }
        if let onCreateRemoteThread, remoteThread == nil {
            var attachments = pendingFiles
            for (index, photo) in pendingPhotos.enumerated() {
                if let data = photo.image.jpegData(compressionQuality: 0.85) {
                    attachments.append(DSHRemote.UploadAttachment(
                        id: photo.identifier,
                        name: "photo-\(index + 1).jpg",
                        mimeType: "image/jpeg",
                        data: data,
                        isImage: true
                    ))
                }
            }
            finishSend()
            onCreateRemoteThread(text, attachments)
            return
        }
        if let remoteThread {
            guard !sendingRemotePrompt, !commandRunning else { return }
            sendingRemotePrompt = true
            let requestID = UUID().uuidString
            Task {
                defer {
                    remoteThread.unconfirmedSends.remove(requestID)
                    sendingRemotePrompt = false
                }
                do {
                    let token = text.dropFirst().prefix(while: { !$0.isWhitespace })
                    if text.hasPrefix("/"), !token.isEmpty {
                        let name = token.lowercased()
                        let builtIn = ["compact", "goal", "plan"].contains(name)
                        if !builtIn, slashCommands == nil {
                            slashCommands = try await remoteThread.remote.slashCommands(sessionID: remoteThread.sessionID)
                        }
                        if builtIn || slashCommands?.contains(where: { $0.name == name }) == true {
                            guard entry.contentView.plainText == text else { return }
                            let bare = text.dropFirst(1 + token.count).allSatisfy(\.isWhitespace)
                            slashQuery = nil
                            showCommandPane(name)
                            if bare && (name == "goal" || name == "plan") { finishSend() }
                            else { runCommand(text) { if entry.contentView.plainText == text { finishSend() } } }
                            return
                        }
                    }
                    entry.animateSendGlass()
                    remoteThread.unconfirmedSends.insert(requestID)
                    var attachments = pendingFiles
                    for (index, photo) in pendingPhotos.enumerated() {
                        if let data = photo.image.jpegData(compressionQuality: 0.85) {
                            attachments.append(DSHRemote.UploadAttachment(
                                id: photo.identifier,
                                name: "photo-\(index + 1).jpg",
                                mimeType: "image/jpeg",
                                data: data,
                                isImage: true
                            ))
                        }
                    }
                    try await remoteThread.remote.prompt(text, attachments: attachments, sessionID: remoteThread.sessionID, requestID: requestID)
                    remoteThread.showAcceptedPrompt(text, attachments: attachments, requestID: requestID, from: sendSource)
                    if entry.contentView.plainText == text,
                       Set(stagedFiles.map(\.id)) == Set(pendingFiles.map(\.id)),
                       Set(stagedPhotos.map(\.identifier)) == Set(pendingPhotos.map(\.identifier)) { finishSend() }
                } catch {
                    let detail = error.localizedDescription
                    let message = detail.contains("already owned by an active write handle")
                        ? "Another DSH process owns this chat. Send from the DSH host that opened it. Your draft is still here."
                        : detail
                    let alert = UIAlertController(title: "Couldn’t Send Prompt", message: message, preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    if view.window != nil { present(alert, animated: true) }
                }
            }
            return
        }
        if showsParityFixture || showsTripleParityFixture {
            parityMessages.append(ConversationMessage(id: UUID(), sender: .local, text: text,
                                                      sentAt: Date()))
            transcript.showMessages(parityMessages, sendSource: sendSource)
            finishSend()
            return
        }
        if seedsInsetHistory {
            seededMessages.append(ConversationMessage(id: UUID(), sender: .local, text: text,
                                                      sentAt: Date()))
            transcript.showMessages(seededMessages, sendSource: sendSource)
            finishSend()
            return
        }
        do {
            transcript.showMessages(try conversation.append(text, from: .local), sendSource: sendSource)
        } catch {
            let alert = UIAlertController(title: "Message couldn’t be saved", message: error.localizedDescription,
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        finishSend()
    }
}

@main
final class ComposerAppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = ComposerSceneDelegate.self
        return configuration
    }
}

private func configureComposerCornerButton(_ button: UIButton, symbol: String,
                                           topInset: CGFloat = 14, trailingInset: CGFloat = 16) {
    var configuration = UIButton.Configuration.plain()
    configuration.image = UIImage(systemName: symbol,
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium))
    configuration.baseForegroundColor = .secondaryLabel
    configuration.contentInsets = NSDirectionalEdgeInsets(top: topInset, leading: 0, bottom: 0, trailing: trailingInset)
    button.configuration = configuration
    button.contentHorizontalAlignment = .trailing
    button.contentVerticalAlignment = .top
}

private final class DSHComposerSheet: UIViewController, CKMessageEntryViewDelegate, UISheetPresentationControllerDelegate {
    private let composer: CKMessageEntryView
    private let showBalloon: () -> Void
    private let finish: (Bool) -> Void
    private var closing = false
    private lazy var editorBottom = composer.contentView.bottomAnchor.constraint(
        equalTo: composer.bottomAnchor, constant: -ceil(entryHeight) - composerRestingInset
    )
    private var editor: UITextView { composer.contentView.textView }

    init(composer: CKMessageEntryView, showBalloon: @escaping () -> Void, finish: @escaping (Bool) -> Void) {
        self.composer = composer
        self.showBalloon = showBalloon
        self.finish = finish
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        sheetPresentationController?.detents = [.large()]
        sheetPresentationController?.delegate = self
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        composer.contentView.limitsVisibleLines = false
        composer.horizontalMargin = composerRestingInset
        composer.bottomCoverInset = composerRestingInset
        composer.glassSendButton.usesNeutralColors = true
        composer.delegate = self
        composer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(composer)

        let content = composer.contentView
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(content)
        composer.contentClipView._background = nil
        composer.bringSubviewToFront(composer.inputButtonContainerView)

        view.keyboardLayoutGuide.ignoresSafeArea = true
        composer.updateSendButton()

        let close = UIButton(type: .system)
        configureComposerCornerButton(close, symbol: "arrow.down.right.and.arrow.up.left",
                                      topInset: 12, trailingInset: 14)
        close.accessibilityLabel = "Collapse composer"
        close.addTarget(self, action: #selector(collapseComposer), for: .touchUpInside)
        close.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(close)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: close.bottomAnchor),
            editorBottom,
            content.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            composer.topAnchor.constraint(equalTo: view.topAnchor),
            composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            composer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            close.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let keyboardTop = view.keyboardLayoutGuide.layoutFrame.minY
        let inset = keyboardTop < view.bounds.maxY - view.safeAreaInsets.bottom
            ? composerInputInset : composerRestingInset
        if composer.horizontalMargin != inset { composer.horizontalMargin = inset }
        composer.bottomCoverInset = inset
        let bottom = -ceil(entryHeight) - inset
        if editorBottom.constant != bottom { editorBottom.constant = bottom }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard isBeingPresented else { return }
        transitionCoordinator?.animate(alongsideTransition: { [composer] _ in
            composer.moveTransitionText(to: composer.contentView)
        })
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        editor.becomeFirstResponder()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard isBeingDismissed, let transitionCoordinator else { return }
        composer.liftControlsForTransition(includeTextPortal: false)
        if !transitionCoordinator.animate(alongsideTransition: nil, completion: { [composer] _ in
            composer.restoreControlsAfterTransition()
        }) {
            composer.restoreControlsAfterTransition()
        }
    }

    @objc private func collapseComposer() {
        close(send: false)
    }

    private func close(send: Bool) {
        guard !closing else { return }
        closing = true
        dismiss(animated: true) { [finish] in finish(send) }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard !closing else { return }
        closing = true
        finish(false)
    }

    func messageEntryView(_ entry: CKMessageEntryView, didMoveToWindow window: UIWindow?) {}
    func messageEntryView(_ entry: CKMessageEntryView, didSelectPlusButton button: UIButton) {
        showBalloon()
    }
    func messageEntryView(_ entry: CKMessageEntryView, didLongPressPlusButton button: UIView) {}
    func messageEntryViewDidChange(_ entry: CKMessageEntryView) {}
    func messageEntryViewSendButtonHit(_ entry: CKMessageEntryView) {
        guard !editor.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        close(send: true)
    }
}

private struct DSHGoalEditor: View {
    @State var objective: String
    let save: (String) async throws -> Void
    @State private var saving = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Goal").font(.headline)
            TextEditor(text: $objective)
                .accessibilityLabel("Goal objective")
            if let failure {
                Text(failure).font(.footnote).foregroundStyle(.secondary)
            }
            Button(saving ? "Saving…" : "Save Goal") {
                let draft = objective.trimmingCharacters(in: .whitespacesAndNewlines)
                saving = true
                failure = nil
                Task {
                    defer { saving = false }
                    do { try await save(draft) }
                    catch { failure = error.localizedDescription }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(saving || objective.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .interactiveDismissDisabled(saving)
    }
}

final class ComposerSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        #if DEBUG && targetEnvironment(simulator)
        if let path = ProcessInfo.processInfo.environment["DSH_REPLAY_SNAPSHOT"],
           let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
           let snapshot = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           snapshot["type"] as? String == "snapshot",
           let url = URL(string: "http://127.0.0.1:1/offline"),
           let remote = try? DSHRemote(loginURL: url) {
            let model = DSHTurns(sessionID: "offline-replay", remote: remote)
            model.apply(snapshot)
            window.rootViewController = UIHostingController(rootView: DSHTranscriptView(model: model, followsGateway: false))
            window.makeKeyAndVisible()
            self.window = window
            return
        }
        #endif
        let arguments = ProcessInfo.processInfo.arguments
        let opensComposerFixture = arguments.contains("--composer-fixture")
            || arguments.contains { $0.hasPrefix("--fixture-") }
            || arguments.contains("--seed-inset-history")
            || arguments.contains("--capture-composer")
            || arguments.contains("--inset-trace")
        let root = opensComposerFixture ? ComposerRootController() : ProjectsSidebar.makeRoot()
        window.rootViewController = root
        window.makeKeyAndVisible()
        self.window = window
    }
}
