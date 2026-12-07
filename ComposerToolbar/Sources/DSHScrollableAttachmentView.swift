import UIKit

// Recovered from OAIMarkdown ScrollableAttachmentView, ChatGPT 1.2026.328.
final class DSHScrollableAttachmentView: UIView {
    var contentView: UIView? {
        didSet {
            guard oldValue !== contentView else { return }
            oldValue?.removeFromSuperview()
            updateContentSize()
        }
    }

    var maxWidth: CGFloat? {
        didSet { if oldValue != maxWidth { updateContentSize() } }
    }

    var showsHorizontalScrollIndicator = true {
        didSet { scrollView?.showsHorizontalScrollIndicator = showsHorizontalScrollIndicator }
    }

    private var contentSize: CGSize = .zero
    private var scrollView: UIScrollView?

    override var intrinsicContentSize: CGSize { contentSize }

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        updateContentSize()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView?.frame = CGRect(x: 0, y: 0, width: maxWidth ?? 0, height: contentSize.height)
    }

    private func updateContentSize() {
        let oldSize = contentSize
        contentSize = contentView?.intrinsicContentSize ?? .zero
        if contentSize != oldSize { super.invalidateIntrinsicContentSize() }
        contentView?.frame = CGRect(origin: .zero, size: contentSize)
        let needsScroll = maxWidth.map { $0 < contentSize.width } ?? false
        if needsScroll != (scrollView != nil) {
            contentView?.removeFromSuperview()
            scrollView?.removeFromSuperview()
            scrollView = nil
            if needsScroll {
                let view = UIScrollView()
                view.clipsToBounds = false
                view.showsHorizontalScrollIndicator = showsHorizontalScrollIndicator
                addSubview(view)
                scrollView = view
            }
        }
        if let contentView, contentView.superview !== (scrollView ?? self) {
            (scrollView ?? self).addSubview(contentView)
        }
        scrollView?.contentSize = contentSize
        isUserInteractionEnabled = (contentView?.isUserInteractionEnabled ?? false) || needsScroll
        setNeedsLayout()
    }
}
