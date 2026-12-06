import UIKit

private let entryHeight: CGFloat = 121 / 3

@objc(CKMessageEntryViewContainerView)
final class CKMessageEntryViewContainerView: UIView {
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
        CGSize(width: size.width, height: measuredTextSize(containerWidth: size.width).height)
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
        textView.frame = CGRect(origin: CGPoint(x: 11 - textView.textContainerInset.left, y: 0), size: size)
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
        let glass = _Glass(.regular.adaptive(true), smoothness: 0).flexible(true)
        contentClipView._background = glass
        plusButton._background = glass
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

final class ComposerRootController: UIViewController, CKMessageEntryViewDelegate {
    private let transcript = CKTranscriptCollectionViewController()
    private let container = CKMessageEntryViewContainerView()
    private let entryView = CKMessageEntryView()
    private lazy var sendMenuPresentation = CKSendMenuPresentation(presentingViewController: self,
                                                                    anchorView: entryView.plusButton)
    private lazy var entryHeightConstraint = entryView.heightAnchor.constraint(equalToConstant: 69)
    private var keyboardVisible = false
    private let conversation = LocalConversation()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        addChild(transcript)
        transcript.view.frame = view.bounds
        view.addSubview(transcript.view)
        transcript.didMove(toParent: self)
        do {
            transcript.showMessages(try conversation.messages())
        } catch {
            NSLog("Could not load local conversation: %@", error.localizedDescription)
        }
        container.frame = view.bounds
        container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(container)
        entryView.delegate = self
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
            entryView.bottomAnchor.constraint(equalTo: keyboardGuide.topAnchor)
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
        transcript.updateInsets(top: view.safeAreaInsets.top,
                                bottom: max(0, view.bounds.maxY - entryView.frame.minY))
    }

    @objc private func keyboardVisibilityWillChange(_ notification: Notification) {
        guard let window = view.window,
              let endFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let frame = view.convert(endFrame, from: window.screen.coordinateSpace)
        let visible = notification.name == UIResponder.keyboardWillShowNotification &&
            frame.minY < view.bounds.maxY - view.safeAreaInsets.bottom
        guard keyboardVisible != visible else { return }
        keyboardVisible = visible
        updateEntryViewHeight()
        // Commit the inset layout while UIKit's keyboard spring is active.
        entryView.layoutIfNeeded()
        container.layoutIfNeeded()
    }

    @objc private func keyboardWillChangeFrame(_: Notification) {
        updateEntryViewHeight()
    }

    private func updateEntryViewHeight() {
        let minimumHeight: CGFloat = keyboardVisible ? 57 : 69
        entryView.horizontalMargin = keyboardVisible ? 16 : 28
        entryView.bottomCoverInset = minimumHeight - 41
        let height = entryView.sizeThatFits(CGSize(width: view.bounds.width, height: minimumHeight)).height
        entryHeightConstraint.constant = height
        view.keyboardLayoutGuide.keyboardDismissPadding = height
    }

    func messageEntryView(_ entry: CKMessageEntryView, didMoveToWindow window: UIWindow?) {}
    func messageEntryView(_ entry: CKMessageEntryView, didSelectPlusButton button: UIButton) {
        sendMenuPresentation.beginPresentation {
#if DEBUG
            captureComposer("menu", in: entry)
#endif
        }
    }
    func messageEntryView(_ entry: CKMessageEntryView, didLongPressPlusButton button: UIView) {}

    func messageEntryViewDidChange(_ entry: CKMessageEntryView) {
        view.setNeedsLayout()
    }

    func messageEntryViewSendButtonHit(_ entry: CKMessageEntryView) {
        let textView = entry.contentView.textView
        guard let text = textView.text, !text.isEmpty else { return }
        let clip = entry.contentClipView
        let sendSource = clip.convert(clip.bounds, to: nil)
        do {
            transcript.showMessages(try conversation.append(text, from: .local), sendSource: sendSource)
        } catch {
            let alert = UIAlertController(title: "Message couldn’t be saved", message: error.localizedDescription,
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        textView.text = ""
        entry.updateSendButton()
        view.layoutIfNeeded()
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
