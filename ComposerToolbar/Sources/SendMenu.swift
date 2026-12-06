import UIKit

private enum SendMenuItem: CaseIterable {
    case camera, photos, audio, images, cash, checkIn, digitalTouch

    var title: String {
        switch self {
        case .camera: "Camera"
        case .photos: "Photos"
        case .audio: "Audio"
        case .images: "#images"
        case .cash: "Apple\u{00a0}Cash"
        case .checkIn: "Check In"
        case .digitalTouch: "Digital Touch"
        }
    }

    var asset: String? {
        let name: String
        switch self {
        case .camera: name = "camera"
        case .photos: name = "photos"
        case .audio: name = "audio"
        case .images, .cash: return nil
        case .checkIn: name = "check-in"
        case .digitalTouch: name = "digital-touch"
        }
        return "send-menu-\(name)-glass-calistoga"
    }

    var identifier: String {
        let plugin: String
        switch self {
        case .camera: plugin = "0000000000:com.apple.FunCamera.MessagesExtension"
        case .photos: plugin = "0000000000:com.apple.mobileslideshow.PhotosMessagesApp"
        case .audio: plugin = "0000000000:com.apple.siri.AudioMessagesApp.AudioMessagesExtension"
        case .images: plugin = "None:com.apple.siri.parsec.HashtagImagesApp.HashtagImagesExtension"
        case .cash: plugin = "None:com.apple.PassbookUIService.PeerPaymentMessagesExtension"
        case .checkIn: plugin = "0000000000:com.apple.SafetyMonitorApp.SafetyMonitorMessages"
        case .digitalTouch: plugin = "0000000000:com.apple.DigitalTouchBalloonProvider"
        }
        return "com.apple.messages.MSMessageExtensionBalloonPlugin:" + plugin
    }
}

final class SendMenuCollectionViewCell: UICollectionViewCell {
    private let imageContainer = UIView()
    private let titleContainer = UIView()
    private let itemImageView = UIImageView()
    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        itemImageView.contentMode = .scaleAspectFit
        titleLabel.textColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.7) : UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1)
        }
        titleLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: 24))
        contentView.addSubview(imageContainer)
        imageContainer.addSubview(itemImageView)
        contentView.addSubview(titleContainer)
        titleContainer.addSubview(titleLabel)
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    fileprivate func configure(_ item: SendMenuItem) {
        if let asset = item.asset {
            itemImageView.image = UIImage(named: asset)
        } else {
            let identifier = item.identifier.components(separatedBy: ":").last!
            itemImageView.image = CKPluginIcon(identifier, traitCollection.displayScale, traitCollection.userInterfaceStyle)
        }
        itemImageView.accessibilityIdentifier = item.asset
        itemImageView.frame.size = item.asset == nil ? CGSize(width: 36, height: 40) : CGSize(width: 54, height: 54)
        setNeedsLayout()
        titleLabel.text = item.title
        accessibilityIdentifier = item.identifier
        accessibilityLabel = item.title
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageContainer.frame = contentView.bounds
        titleContainer.frame = contentView.bounds
        itemImageView.center = CGPoint(x: 54, y: bounds.midY)
        let size = titleLabel.sizeThatFits(CGSize(width: bounds.width - 99, height: bounds.height))
        titleLabel.frame = CGRect(x: 99, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
    }
}

@objc(CKSendMenuViewController)
final class CKSendMenuViewController: UIViewController, UICollectionViewDelegate {
    private static let rowHeight: CGFloat = 66
    private static let prototypeMaximumWidth: CGFloat = 320
    private static let preferredNumberOfItems: CGFloat = 6.6
    private static let bottomInset: CGFloat = 21
    var didSelectExtension: ((String) -> Void)?

    private var dataSource: UICollectionViewDiffableDataSource<Int, SendMenuItem>?
    private var hasAppliedInitialSnapshot = false

    override func loadView() {
        view = UIView(frame: .zero)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let layout = UICollectionViewCompositionalLayout { _, _ in
            let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(Self.rowHeight))
            let item = NSCollectionLayoutItem(layoutSize: size)
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: size, subitems: [item])
            let section = NSCollectionLayoutSection(group: group)
            section.contentInsets.top = 21
            return section
        }
        let collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.showsVerticalScrollIndicator = false
        collection.showsHorizontalScrollIndicator = false
        collection.delaysContentTouches = false
        collection.translatesAutoresizingMaskIntoConstraints = false
        collection.delegate = self
        view.addSubview(collection)
        NSLayoutConstraint.activate([
            collection.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collection.topAnchor.constraint(equalTo: view.topAnchor),
            collection.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        collection.register(SendMenuCollectionViewCell.self, forCellWithReuseIdentifier: "SendMenuCollectionViewCell")
        dataSource = UICollectionViewDiffableDataSource(collectionView: collection) { view, index, item in
            guard let cell = view.dequeueReusableCell(withReuseIdentifier: "SendMenuCollectionViewCell", for: index)
                as? SendMenuCollectionViewCell else { return nil }
            cell.configure(item)
            return cell
        }
        updatePreferredContentSize()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard !hasAppliedInitialSnapshot else { return }
        hasAppliedInitialSnapshot = true
        var snapshot = NSDiffableDataSourceSnapshot<Int, SendMenuItem>()
        snapshot.appendSections([0])
        snapshot.appendItems(SendMenuItem.allCases)
        dataSource?.apply(snapshot, animatingDifferences: false)
    }

    @objc func updatePreferredContentSize() {
        preferredContentSize = CGSize(width: Self.prototypeMaximumWidth,
                                      height: Self.rowHeight * Self.preferredNumberOfItems + Self.bottomInset)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let item = dataSource?.itemIdentifier(for: indexPath) else { return }
        didSelectExtension?(item.identifier)
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }
}

final class CKSendMenuPopoverContainerViewController: UIViewController {
    var didDisappear: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil { didDisappear?() }
    }

    func updateChildViewController(_ child: UIViewController) {
        addChild(child)
        child.view.frame = view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(child.view)
        child.didMove(toParent: self)
    }
}

final class CKSendMenuPresentation: NSObject, UIPopoverPresentationControllerDelegate {
    private enum State { case idle, presenting, presented, dismissing }
    private var state = State.idle
    private weak var presentingViewController: UIViewController?
    private weak var anchorView: UIView?
    private weak var container: CKSendMenuPopoverContainerViewController?
    private var keyboardSnapshot: UIView?
    var didSelectExtension: ((String) -> Void)?

    init(presentingViewController: UIViewController, anchorView: UIView) {
        self.presentingViewController = presentingViewController
        self.anchorView = anchorView
    }

    func beginPresentation(keyboardVisible: Bool, withCompletion completion: @escaping () -> Void) {
        if state == .presented && container?.presentingViewController == nil {
            state = .idle
        }
        guard state == .idle, let root = presentingViewController, let anchor = anchorView,
              let window = anchor.window else {
            completion()
            return
        }
        let presenter = root.presentedViewController ?? root
        guard !presenter.isBeingPresented, !presenter.isBeingDismissed,
              presenter.presentedViewController == nil else {
            completion()
            return
        }
        state = .presenting
        let controller = CKSendMenuViewController()
        controller.didSelectExtension = { [weak self] identifier in
            guard let self else { return }
            self.dismiss(animated: true) { self.didSelectExtension?(identifier) }
        }
        let container = CKSendMenuPopoverContainerViewController()
        container.didDisappear = { [weak self] in self?.finishPresentation() }
        self.container = container
        container.modalPresentationStyle = .popover
        container.updateChildViewController(controller)
        container.preferredContentSize = controller.preferredContentSize
        if let popover = container.popoverPresentationController {
            CKApplySendMenuPopoverChrome(popover)
            popover.delegate = self
            popover.sourceView = anchor
        }
        if !UserDefaults.standard.bool(forKey: "ChatKitSendMenuPopoverZoomTransitionDisabled") {
            container.preferredTransition = .zoom(options: nil, sourceViewProvider: { [weak anchor] _ in anchor })
        }
        if keyboardVisible { keyboardSnapshot = CKAddSendMenuKeyboardSnapshot(window) }
        presenter.present(container, animated: true) {
            self.state = .presented
            completion()
        }
    }

    func dismiss(animated: Bool, completion: @escaping () -> Void) {
        guard state == .presented, let container else {
            completion()
            return
        }
        state = .dismissing
        container.dismiss(animated: animated) {
            self.finishPresentation()
            completion()
        }
    }

    func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle {
        .none
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        finishPresentation()
    }

    private func finishPresentation() {
        if let keyboardSnapshot {
            CKRemoveSendMenuKeyboardSnapshot(keyboardSnapshot)
            self.keyboardSnapshot = nil
        }
        state = .idle
    }
}
