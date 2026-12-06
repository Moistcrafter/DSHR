import UIKit

@objc(CKTranscriptCollectionView)
final class CKTranscriptCollectionView: UICollectionView {}

@objc(CKTranscriptCompositionalLayout)
final class CKTranscriptCompositionalLayout: UICollectionViewCompositionalLayout {}

@objc(CKTranscriptCollectionViewController)
final class CKTranscriptCollectionViewController: UIViewController, UICollectionViewDataSource {
    private let showsIncomingFixture = ProcessInfo.processInfo.arguments.contains("--incoming-bubble-fixture")
    private let showsOutgoingFixture = ProcessInfo.processInfo.arguments.contains("--outgoing-bubble-fixture")
    private var messages: [ConversationMessage] = []
    private var scrollToLatest = false
    private var pendingSendSource: CGRect?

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
        view = collection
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
        self.messages = messages
        scrollToLatest = !messages.isEmpty
        pendingSendSource = sendSource
        guard let collection = view as? UICollectionView else { return }
        if append {
            let previous = IndexPath(item: previousCount - 1, section: 0)
            (collection.cellForItem(at: previous) as? CKTranscriptBalloonCell)?
                .setHasTail(hasTail(at: previous.item), animated: true)
            collection.insertItems(at: [IndexPath(item: previousCount, section: 0)])
        } else {
            collection.reloadData()
        }
    }

    private func hasTail(at index: Int) -> Bool {
        index + 1 == messages.count || !messages[index].isContiguous(with: messages[index + 1])
    }

    func updateInsets(top: CGFloat, bottom: CGFloat) {
        guard !showsIncomingFixture, !showsOutgoingFixture, let collection = view as? UICollectionView else { return }
        let insets = UIEdgeInsets(top: top, left: 0, bottom: bottom, right: 0)
        if collection.contentInset != insets {
            collection.contentInset = insets
            collection.verticalScrollIndicatorInsets = insets
        }
        if scrollToLatest {
            scrollToLatest = false
            collection.layoutIfNeeded()
            let latest = IndexPath(item: messages.count - 1, section: 0)
            collection.scrollToItem(at: latest, at: .bottom, animated: false)
            collection.layoutIfNeeded()
            if let source = pendingSendSource {
                pendingSendSource = nil
                (collection.cellForItem(at: latest) as? CKTranscriptBalloonCell)?.animateSend(from: source)
            }
        }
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
