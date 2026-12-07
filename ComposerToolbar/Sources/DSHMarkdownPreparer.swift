import struct Markdown.BlockQuote
import struct Markdown.CodeBlock
import struct Markdown.Document
import struct Markdown.Image
import struct Markdown.Paragraph
import struct Markdown.Heading
import struct Markdown.Table
import struct Markdown.SourceLocation
import protocol Markdown.BlockMarkup
import protocol Markdown.Markup
import SwiftUI
import SwiftStreamingMarkdown
import RillCore

enum DSHMarkdownSection {
    case prose(RenderableDocument)
    case quote(RenderableDocument)
    case image(RenderableDocument)
    case math(String)
    case workspaceImage(path: String, alt: String)
}

private let dshInlineCodeColor = Color(uiColor: UIColor { traits in
    UIColor(white: (traits.userInterfaceStyle == .dark ? 146 : 96) / 255.0, alpha: 1)
})

func dshMarkdownConfig(for category: UIContentSizeCategory, foreground: Color?, animateText: Bool) -> MarkdownRenderConfig {
    let traits = UITraitCollection(preferredContentSizeCategory: category)
    func systemFonts(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular, monospaced: Bool = false) -> TextFonts {
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize
        let normal = monospaced ? UIFont.monospacedSystemFont(ofSize: size, weight: weight)
            : UIFont.systemFont(ofSize: size, weight: weight)
        return TextFonts(normal: normal,
                         italic: .italicSystemFont(ofSize: size), bold: .boldSystemFont(ofSize: size),
                         boldItalic: nil, preferredLetterSpacing: nil, preferredLineHeight: nil)
    }
    let fonts = systemFonts(.body)
    let primary = foreground ?? Color(uiColor: UIColor { traits in
        UIColor(white: traits.userInterfaceStyle == .dark ? 1 : 13 / 255.0, alpha: 1)
    })
    let body = MarkdownRenderConfig.MarkdownTextStyle(textFonts: fonts, textColor: primary)
    return MarkdownRenderConfig(
        shouldAnimateText: animateText,
        blockQuoteStyle: .init(textFonts: fonts, textColor: dshThinkingTextColor),
        headingStyle: .init(h1Font: systemFonts(.title1, weight: .bold), h2Font: systemFonts(.title2, weight: .bold),
                            h3Font: systemFonts(.title3, weight: .semibold), h4Font: systemFonts(.headline),
                            h5Font: systemFonts(.subheadline, weight: .semibold), h6Font: systemFonts(.footnote, weight: .semibold),
                            textColor: primary),
        orderedListStyle: body,
        paragraphStyle: body,
        tableStyle: .init(textFonts: fonts, headerTextColor: primary, regularTextColor: primary,
                          headerBackgroundColor: Color(uiColor: .tertiarySystemFill),
                          borderColor: Color(uiColor: .separator), actionButtonColor: primary),
        inlineStyle: .init(boldTextColor: primary, linkTextFont: fonts.normal, linkTextColor: primary,
                           linkUnderlineStyle: .single, codeTextFont: .monospacedSystemFont(ofSize: fonts.normal.pointSize, weight: .regular),
                           codeTextColor: dshInlineCodeColor, codeBackgroundColor: .clear,
                           codeUnderlineColor: dshInlineCodeColor),
        codeBlockConfig: .init(theme: .grayscale, backgroundColor: Color(uiColor: .tertiarySystemFill),
                               foregroundColor: dshThinkingTextColor, codeTextFonts: systemFonts(.body, monospaced: true),
                               chromeTextFonts: systemFonts(.caption1)),
        thematicBreakColor: Color(uiColor: .separator),
        imageConfig: .init(enabled: true, allowedImageTypes: [.remote(allowedDomains: [])])
    )
}

@MainActor
enum DSHMarkdownPreparer {
    static func prepare(
        _ text: String,
        model: DSHTurns,
        config: MarkdownRenderConfig,
        streamingParser: IncrementalParser = IncrementalParser(),
        relativeTo directory: String? = nil
    ) async -> [DSHMarkdownSection] {
        streamingParser.consume(snapshot: text)
        var input = text
        var openMath: String?
        if case .mathBlock(let math)? = streamingParser.document.blocks.last, !math.isClosed {
            let openers = text.ranges(of: #/(?m)^[ \t]{0,3}(?:\$\$|\\\[)/#)
            for opener in openers.reversed() {
                let suffix = Array(text[opener.lowerBound...].utf8)
                let blocks = BlockLexer.lex(suffix[...])
                if blocks.count == 1, case .mathBlock(let candidate) = blocks[0], candidate == math {
                    input = String(text[..<opener.lowerBound])
                    openMath = math.latex
                    break
                }
            }
        }
        input = autolinkBareURLs(dollarMathAsParenthesized(input))
        let parsed = await MarkdownParserImpl().parse(text: input, option: .init(speculativeRewrite: false, imageSupport: true))
        var rendered = await render(parsed.document, model: model, config: config, relativeTo: directory)
        if let openMath { rendered.append(.math(openMath)) }
        return rendered
    }

    static func prepareBatch(
        texts: [String],
        model: DSHTurns,
        category: UIContentSizeCategory,
        existingMarkdown: [String: [DSHMarkdownSection]],
        existingImages: [String: Data]
    ) async -> (markdown: [String: [DSHMarkdownSection]], images: [String: Data]) {
        let config = dshMarkdownConfig(for: category, foreground: nil, animateText: false)
        var cache = existingMarkdown
        for text in Set(texts) where !text.isEmpty && cache[text] == nil {
            cache[text] = await prepare(text, model: model, config: config)
            if Task.isCancelled { return (existingMarkdown, existingImages) }
        }
        let images = await loadImages(in: cache, model: model, excluding: existingImages)
        return (cache, images)
    }

    static func loadImages(
        in markdown: [String: [DSHMarkdownSection]],
        model: DSHTurns,
        excluding existing: [String: Data]
    ) async -> [String: Data] {
        let paths = Set(markdown.values.flatMap { sections in
            sections.compactMap { section -> String? in
                if case .workspaceImage(let path, _) = section { return path }
                return nil
            }
        }).subtracting(existing.keys)
        guard !paths.isEmpty else { return existing }
        return await withTaskGroup(of: (String, Data?).self, returning: [String: Data].self) { group in
            for path in paths {
                group.addTask { (path, try? await model.remote.workspaceImage(path: path)) }
            }
            var result = existing
            for await (path, data) in group {
                if let data { result[path] = data }
            }
            return result
        }
    }

    private static func autolinkBareURLs(_ source: String) -> String {
        guard source.contains("http://") || source.contains("https://") else { return source }
        let pattern = #/https?://[^\s<>()\[\]`"']+/#
        var result = ""
        var inFence = false
        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFence.toggle()
                result += line + "\n"
                continue
            }
            if inFence {
                result += line + "\n"
                continue
            }
            let parts = line.split(separator: "`", omittingEmptySubsequences: false)
            var rebuilt = ""
            for (idx, part) in parts.enumerated() {
                if idx > 0 { rebuilt += "`" }
                if idx % 2 == 1 {
                    rebuilt += part
                } else {
                    let segment = String(part)
                    var out = ""
                    var cursor = segment.startIndex
                    for match in segment.matches(of: pattern) {
                        out += segment[cursor..<match.range.lowerBound]
                        let prev = match.range.lowerBound > segment.startIndex
                            ? segment[segment.index(before: match.range.lowerBound)]
                            : nil
                        if prev == "(" || prev == "<" || prev == "\"" || prev == "'" {
                            out += segment[match.range]
                        } else {
                            var url = String(segment[match.range])
                            var trailing = ""
                            while let last = url.last, ".,;:!?".contains(last) {
                                trailing = String(last) + trailing
                                url.removeLast()
                            }
                            out += "[\(url)](\(url))\(trailing)"
                        }
                        cursor = match.range.upperBound
                    }
                    out += segment[cursor...]
                    rebuilt += out
                }
            }
            result += rebuilt + "\n"
        }
        if !source.hasSuffix("\n"), result.hasSuffix("\n") { result.removeLast() }
        return result
    }

    private static func dollarMathAsParenthesized(_ source: String) -> String {
        guard source.contains("$") else { return source }
        let bytes = Array(source.utf8)
        var lineStarts = [0]
        for (index, byte) in bytes.enumerated() where byte == 10 { lineStarts.append(index + 1) }
        func index(_ location: SourceLocation) -> String.Index? {
            guard location.line > 0, location.line <= lineStarts.count, location.column > 0 else { return nil }
            let offset = lineStarts[location.line - 1] + location.column - 1
            guard offset <= bytes.count else { return nil }
            let utf8Index = source.utf8.index(source.utf8.startIndex, offsetBy: offset)
            return String.Index(utf8Index, within: source)
        }
        var replacements: [(Range<String.Index>, String)] = []
        func collect(_ node: any Markup) {
            if node is Markdown.Paragraph || node is Markdown.Heading || node is Markdown.Table.Cell {
                guard let range = node.range, let start = index(range.lowerBound), let end = index(range.upperBound), start <= end else { return }
                let raw = source[start..<end]
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.hasPrefix("$$"), !trimmed.hasPrefix(#"\["#) else { return }
                for span in InlineParser.dollarMathRanges(raw) {
                    let lower = raw.index(raw.startIndex, offsetBy: span.lowerBound)
                    let upper = raw.index(raw.startIndex, offsetBy: span.upperBound)
                    let delimiter = raw[lower...].hasPrefix("$$") ? 2 : 1
                    if delimiter == 2 {
                        let lineStart = raw[..<lower].lastIndex(of: "\n").map { raw.index(after: $0) } ?? raw.startIndex
                        let lineEnd = raw[upper...].firstIndex(of: "\n") ?? raw.endIndex
                        if raw[lineStart..<lower].allSatisfy(\.isWhitespace) && raw[upper..<lineEnd].allSatisfy(\.isWhitespace) {
                            continue
                        }
                    }
                    let latex = raw[raw.index(lower, offsetBy: delimiter)..<raw.index(upper, offsetBy: -delimiter)]
                    replacements.append((lower..<upper, #"\("# + latex + #"\)"#))
                }
                return
            }
            for child in node.children { collect(child) }
        }
        collect(Markdown.Document(parsing: source))
        var result = source
        for (range, replacement) in replacements.reversed() { result.replaceSubrange(range, with: replacement) }
        return result
    }

    private static func render(_ document: Markdown.Document, model: DSHTurns, config: MarkdownRenderConfig, relativeTo directory: String?) async -> [DSHMarkdownSection] {
        var result: [DSHMarkdownSection] = []
        var prose: [any Markup] = []
        for case let block as any BlockMarkup in document.children {
            if let quote = block as? Markdown.BlockQuote {
                if !prose.isEmpty {
                    result.append(.prose(await RenderableDocument(document: document.withUncheckedChildren(prose) as! Markdown.Document, config: config)))
                    prose.removeAll(keepingCapacity: true)
                }
                let innerChildren = Array(quote.children)
                let quoteDoc = await RenderableDocument(document: document.withUncheckedChildren(innerChildren) as! Markdown.Document, config: config)
                result.append(.quote(quoteDoc))
                continue
            }
            if let code = block as? Markdown.CodeBlock, code.language == "blockmath" {
                if !prose.isEmpty {
                    result.append(.prose(await RenderableDocument(document: document.withUncheckedChildren(prose) as! Markdown.Document, config: config)))
                    prose.removeAll(keepingCapacity: true)
                }
                result.append(.math(code.code.trimmingCharacters(in: .whitespacesAndNewlines)))
                continue
            }
            guard let paragraph = block as? Paragraph, paragraph.childCount == 1,
                  let image = paragraph.child(at: 0) as? Markdown.Image else {
                prose.append(block)
                continue
            }
            if !prose.isEmpty {
                result.append(.prose(await RenderableDocument(document: document.withUncheckedChildren(prose) as! Markdown.Document, config: config)))
                prose.removeAll(keepingCapacity: true)
            }
            if let source = image.source, let path = model.workspaceImagePath(source, relativeTo: directory) {
                result.append(.workspaceImage(path: path, alt: image.plainText))
            } else {
                result.append(.image(await RenderableDocument(document: Markdown.Document([paragraph]), config: config)))
            }
        }
        if !prose.isEmpty {
            result.append(.prose(await RenderableDocument(document: document.withUncheckedChildren(prose) as! Markdown.Document, config: config)))
        }
        return result
    }
}
