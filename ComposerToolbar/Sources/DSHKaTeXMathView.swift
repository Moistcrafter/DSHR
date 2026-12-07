import UIKit
import WebKit

// The HTML container and intrinsic-size measurement follow KatexMathLabel in
// the owner-provided ChatGPT 1.2026.328 binary.
final class DSHKaTeXMathView: UIView, WKNavigationDelegate {
    var onSizeChange: (() -> Void)?
    private let webView = WKWebView()
    private var loaded = false
    private var revision = 0
    private var latex = ""
    private var displayMode = false
    private var fontSize: CGFloat = 17
    private var contentSize: CGSize?

    override init(frame: CGRect) {
        super.init(frame: frame)
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        addSubview(webView)
        if let url = Bundle.main.url(forResource: "math", withExtension: "html", subdirectory: "KaTeX") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize {
        contentSize ?? CGSize(width: fontSize, height: fontSize)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        webView.frame = bounds
    }

    func update(latex: String, displayMode: Bool, fontSize: CGFloat) {
        guard self.latex != latex || self.displayMode != displayMode || self.fontSize != fontSize else { return }
        self.latex = latex
        self.displayMode = displayMode
        self.fontSize = fontSize
        render()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded = true
        render()
    }

    private func render() {
        guard loaded else { return }
        revision += 1
        let current = revision
        webView.callAsyncJavaScript("""
            renderMath(latex, displayMode, fontSize);
            await document.fonts.ready;
            const container = document.getElementById('katex-container');
            return { width: container.scrollWidth, height: container.scrollHeight };
            """, arguments: ["latex": latex, "displayMode": displayMode, "fontSize": Double(fontSize)],
            in: nil, in: .page) { [weak self] result in
            guard let self, current == self.revision, case .success(let value) = result,
                  let size = value as? [String: NSNumber],
                  let width = size["width"]?.doubleValue, let height = size["height"]?.doubleValue,
                  width.isFinite, height.isFinite, width > 0, height > 0 else { return }
            let measured = CGSize(width: width, height: height)
            guard measured != self.contentSize else { return }
            self.contentSize = measured
            self.invalidateIntrinsicContentSize()
            self.onSizeChange?()
        }
    }
}

final class DSHKaTeXInlineAttachment: NSTextAttachment {
    override var usesTextAttachmentView: Bool { true }

    override func viewProvider(for parentView: UIView?, location: any NSTextLocation, textContainer: NSTextContainer?) -> NSTextAttachmentViewProvider? {
        DSHKaTeXInlineProvider(textAttachment: self, parentView: parentView,
                               textLayoutManager: textContainer?.textLayoutManager, location: location)
    }
}

final class DSHKaTeXInlineProvider: NSTextAttachmentViewProvider {
    private weak var parentTextView: UIView?
    private struct Payload: Decodable {
        let latex: String
        let fontSize: CGFloat
    }

    required override init(textAttachment: NSTextAttachment, parentView: UIView?, textLayoutManager: NSTextLayoutManager?, location: any NSTextLocation) {
        parentTextView = parentView
        super.init(textAttachment: textAttachment, parentView: parentView, textLayoutManager: textLayoutManager, location: location)
        tracksTextAttachmentViewBounds = true
    }

    override func loadView() {
        let math = DSHKaTeXMathView()
        if let data = textAttachment?.contents, let payload = try? JSONDecoder().decode(Payload.self, from: data) {
            math.update(latex: payload.latex, displayMode: false, fontSize: payload.fontSize)
            math.accessibilityLabel = payload.latex
        }
        math.onSizeChange = { [weak self, weak math] in
            guard let self, let math, let manager = self.textLayoutManager,
                  let end = manager.textContentManager?.location(self.location, offsetBy: 1),
                  let range = NSTextRange(location: self.location, end: end) else { return }
            self.textAttachment?.bounds.size = math.intrinsicContentSize
            manager.invalidateLayout(for: range)
            var ancestor = self.parentTextView
            while let current = ancestor, !(current is UITextView) { ancestor = current.superview }
            ancestor?.invalidateIntrinsicContentSize()
        }
        view = math
    }

    override func attachmentBounds(for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
                                   textContainer: NSTextContainer?, proposedLineFragment: CGRect, position: CGPoint) -> CGRect {
        guard let math = view as? DSHKaTeXMathView else { return .zero }
        let size = math.intrinsicContentSize
        let font = attributes[.font] as? UIFont ?? .preferredFont(forTextStyle: .body)
        return CGRect(x: 0, y: (font.xHeight - size.height) / 2, width: size.width.rounded(.up), height: size.height.rounded(.up))
    }
}
