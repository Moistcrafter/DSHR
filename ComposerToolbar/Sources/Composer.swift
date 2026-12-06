import UIKit
import PhotosUI

private let entryHeight: CGFloat = 121 / 3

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
    override init(frame: CGRect) {
        super.init(frame: frame)
        var style = Configuration.filled()
        style.cornerStyle = .capsule
        style.image = UIImage(systemName: "arrow.up", withConfiguration:
            UIImage.SymbolConfiguration(pointSize: CKDefaultSendSymbolFont().pointSize, weight: .bold, scale: .medium))
        style.baseForegroundColor = .white
        style.baseBackgroundColor = .blue
        configuration = style
        configurationUpdateHandler = { button in
            guard var style = button.configuration else { return }
            style.baseBackgroundColor = UIColor(named: "CKBlueBalloonColor1")
            style.baseForegroundColor = .white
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
    var onTextChange: (() -> Void)?
    var onRemovePhoto: ((String) -> Void)?
    private let photoShelf = UIScrollView()
    private var photoPreviews: [(image: UIImageView, remove: UIButton)] = []

    private var photoPreviewHeight: CGFloat { traitCollection.userInterfaceIdiom == .pad ? 195 : 155 }
    private var photoShelfInset: CGFloat { photoPreviews.isEmpty ? 0 : photoPreviewHeight + 13 }

    func showStagedPhotos(_ photos: [(identifier: String, image: UIImage)]) {
        for preview in photoPreviews {
            preview.image.removeFromSuperview()
            preview.remove.removeFromSuperview()
        }
        photoPreviews = photos.map { photo in
            let preview = UIImageView(image: photo.image)
            preview.contentMode = .scaleAspectFill
            preview.backgroundColor = .quaternarySystemFill
            preview.clipsToBounds = true
            CKSetContinuousCornerRadius(preview, 12.5)
            let remove = CKMaterialCloseButton(frame: .zero)
            remove.addAction(UIAction { [weak self] _ in self?.onRemovePhoto?(photo.identifier) },
                             for: .touchUpInside)
            photoShelf.addSubview(preview)
            photoShelf.addSubview(remove)
            return (preview, remove)
        }
        photoShelf.isHidden = photos.isEmpty
        pluginDividerLine.isHidden = photos.isEmpty
        textView.setPlaceholderText(photos.isEmpty ? "iMessage" : "Add comment or Send")
        needsTextLayout = true
        setNeedsLayout()
        onTextChange?()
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
        textView.delegate = self
        addSubview(textView)
        photoShelf.accessibilityIdentifier = "scroll_view"
        photoShelf.contentInsetAdjustmentBehavior = .never
        photoShelf.showsHorizontalScrollIndicator = false
        photoShelf.showsVerticalScrollIndicator = false
        photoShelf.isHidden = true
        addSubview(photoShelf)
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
        CGSize(width: size.width, height: measuredTextSize(containerWidth: size.width).height + photoShelfInset)
    }

    private func measuredTextSize(containerWidth: CGFloat) -> CGSize {
        let width = max(0, containerWidth - 11 - 133 / 3)
        let measured = textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(entryHeight, measured.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard needsTextLayout else { return }
        let size = measuredTextSize(containerWidth: bounds.width)
        textView.placeHolderWidth = max(0, size.width - 10)
        photoShelf.frame = CGRect(x: 0, y: 6, width: bounds.width, height: photoPreviewHeight)
        var x: CGFloat = 6
        for (preview, remove) in photoPreviews {
            guard let image = preview.image, image.size.height > 0 else { continue }
            let width = min(bounds.width - 12, photoPreviewHeight * image.size.width / image.size.height)
            preview.frame = CGRect(x: x, y: 0, width: width, height: photoPreviewHeight)
            remove.frame = CGRect(x: preview.frame.maxX - 24, y: 4, width: 20, height: 19 + 1.0 / 3)
            x = preview.frame.maxX + 6
        }
        photoShelf.contentSize = CGSize(width: x, height: photoPreviewHeight)
        pluginDividerLine.frame = CGRect(x: 16, y: photoShelfInset - 1,
                                        width: max(0, bounds.width - 32), height: 1)
        textView.frame = CGRect(origin: CGPoint(x: 11 - textView.textContainerInset.left, y: photoShelfInset), size: size)
        contentSize = CGSize(width: bounds.width, height: textView.frame.maxY)
        needsTextLayout = false
    }

    func textViewDidChange(_ textView: UITextView) {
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
        max(0, width - 2 * horizontalMargin - 52)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let coverHeight = contentView.sizeThatFits(CGSize(width: coverWidth(for: size.width), height: size.height)).height
        return CGSize(width: size.width, height: size.height + coverHeight - entryHeight)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        inputButtonContainerView.frame = bounds
        let left = horizontalMargin + 52
        let width = coverWidth(for: bounds.width)
        let height = contentView.sizeThatFits(CGSize(width: width, height: bounds.height)).height
        let coverBottom = bounds.height - bottomCoverInset
        let cover = CGRect(x: left, y: coverBottom - height, width: width, height: height)
        let textView = contentView.textView
        let center = pixelAligned(coverBottom - textView.textContainerInset.bottom - (textView.font?.lineHeight ?? 0) / 2)
        configurePlusButtonFrame(oneLinePlaceHolderCenterY: center)
        contentClipView.frame = cover
        contentView.frame = contentClipView.bounds
        _layoutSendButtonAndCharacterCount(withCoverFrame: cover, oneLinePlaceHolderCenterY: center)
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
        let frame = CGRect(x: pixelAligned(cover.maxX - size.width - 19 / 3),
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
        let hasContent = !contentView.textView.text.isEmpty
        glassSendButton.isHidden = !hasContent
        glassSendButton.isEnabled = hasContent
        glassSendButton.isUserInteractionEnabled = hasContent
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
                                    UISheetPresentationControllerDelegate {
    private let transcript = CKTranscriptCollectionViewController()
    private let container = CKMessageEntryViewContainerView()
    private let entryView = CKMessageEntryView()
    private lazy var sendMenuPresentation = CKSendMenuPresentation(presentingViewController: self,
                                                                    anchorView: entryView.plusButton)
    private lazy var entryHeightConstraint = entryView.heightAnchor.constraint(equalToConstant: 69)
    private lazy var keyboardAlignment = entryView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
    private var photoAlignment: NSLayoutConstraint?
    private var photoCompactHeight: CGFloat = 0
    private let photoCompactDetent = UISheetPresentationController.Detent.Identifier("keyboard")
    private var stagedPhotos: [(identifier: String, image: UIImage)] = []
    private var photoLoad: Task<Void, Never>?
    private var keyboardVisible = false
    private let conversation = LocalConversation()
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
        } else {
            do {
                transcript.showMessages(try conversation.messages())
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
        entryView.contentView.onRemovePhoto = { [weak self] identifier in
            guard let self else { return }
            self.photoLoad?.cancel()
            self.stagedPhotos.removeAll { $0.identifier == identifier }
            self.entryView.contentView.showStagedPhotos(self.stagedPhotos)
            (self.presentedViewController as? PHPickerViewController)?.deselectAssets(withIdentifiers: [identifier])
        }
        entryView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(entryView)
        let keyboardGuide = view.keyboardLayoutGuide
        keyboardGuide.followsUndockedKeyboard = false
        keyboardGuide.followUndockedKeyboard(ofTypes: 28)
        keyboardGuide.ignoresSafeArea = true
        NSLayoutConstraint.activate([
            entryView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            entryView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            entryHeightConstraint,
            keyboardAlignment
        ])
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyboardVisibilityWillChange(_:)),
                                                   name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateTranscriptInsets()
#if DEBUG
        captureComposer("empty", in: entryView)
#endif
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateEntryViewHeight()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateTranscriptInsets()
    }

    private func updateTranscriptInsets() {
        guard entryView.frame.minY > 0, entryView.frame.height > 0 else { return }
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
        let followsInput = keyboardVisible || photoAlignment != nil
        let minimumHeight: CGFloat = followsInput ? 57 : 69
        entryView.horizontalMargin = followsInput ? 16 : 28
        entryView.bottomCoverInset = minimumHeight - 41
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
        if !results.isEmpty, let sheet = picker.sheetPresentationController {
            sheet.animateChanges {
                sheet.selectedDetentIdentifier = photoCompactDetent
            }
            photoLoad?.cancel()
            photoLoad = Task { [weak self] in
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
                self.entryView.contentView.showStagedPhotos(photos)
            }
            return
        }
        picker.dismiss(animated: true) { [weak self] in self?.restoreComposerAlignment() }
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
        view.setNeedsLayout()
    }

    func messageEntryViewSendButtonHit(_ entry: CKMessageEntryView) {
        let textView = entry.contentView.textView
        guard let text = textView.text, !text.isEmpty else { return }
        let content = entry.contentView
        let sendSource = content.convert(content.bounds, to: nil)
            .offsetBy(dx: 0, dy: -content.contentOffset.y)
        let clearsMultilineComposer = content.bounds.height > entryHeight
        let previousEntryHeight = entryHeightConstraint.constant
        func finishSend() {
            textView.text = ""
            entry.updateSendButton()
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

final class ComposerSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = ComposerRootController()
        window.makeKeyAndVisible()
        self.window = window
    }
}
