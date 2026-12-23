import AppKit

final class MarkdownHighlighter {
    private enum Kind { case heading, strong, emphasis, code, quote, marker, link, strike }
    private struct Span { let range: NSRange; let kind: Kind }
    struct FencedBlock {
        let range: NSRange
        let openingMarkerRange: NSRange
        let contentRange: NSRange
        let language: String
        let isClosed: Bool
    }
    private let theme: EditorTheme
    private let codeHighlighter: CodeHighlighter
    private(set) var fencedRanges: [NSRange] = []
    private let rules: [(NSRegularExpression, Kind)]
    private let inlineCode = try! NSRegularExpression(pattern: #"(?<![\\`])(`+)(?!`)[^\r\n]+?\1(?!`)"#)
    private static let fenceStart = try! NSRegularExpression(pattern: #"^ {0,3}(`{3,}|~{3,})"#)

    init(theme: EditorTheme = .solarizedLight) {
        self.theme = theme
        codeHighlighter = CodeHighlighter(theme: theme)
        let patterns: [(String, Kind)] = [
            (#"(?m)^ {0,3}#{1,6}(?:[ \t]+|$)[^\r\n]*"#, .heading),
            (#"(?m)^[^\r\n]+\r?\n {0,3}(?:=+|-+)[ \t]*$"#, .heading),
            (#"(?m)^[ \t]*>[^\r\n]*"#, .quote),
            (#"(?m)^[ \t]*(?:[-+*]|[0-9]+[.)])[ \t]+(?:\[[ xX]\][ \t]+)?"#, .marker),
            (#"(?<!\\)(?:\*\*[^\r\n]+?\*\*|__[^\r\n]+?__)"#, .strong),
            (#"(?<![\\*])\*(?!\*)[^\r\n*]+?\*(?!\*)|(?<![\\_\w])_(?!_)[^\r\n_]+?_(?![\w_])"#, .emphasis),
            (#"(?<!\\)~~[^\r\n]+?~~"#, .strike),
            (#"!?\[[^\]\r\n]*\]\([^\)\r\n]*\)|https?://[^\s<>]+"#, .link)
        ]
        rules = patterns.map { (try! NSRegularExpression(pattern: $0.0), $0.1) }
    }

    func apply(to view: NSTextView) {
        guard let layout = view.layoutManager else { return }
        let text = view.string as NSString
        let full = NSRange(location: 0, length: text.length)
        // Temporary attributes affect display only: no text mutations or undo entries.
        for key in [NSAttributedString.Key.foregroundColor, .backgroundColor] {
            layout.removeTemporaryAttribute(key, forCharacterRange: full)
        }
        let blocks = Self.fencedBlocks(in: text)
        let fences = blocks.map(\.range)
        fencedRanges = fences
        let inline = inlineCode.matches(in: view.string, range: full).map(\.range).filter {
            range in !fences.contains { NSIntersectionRange($0, range).length > 0 }
        }
        var spans: [Span] = []
        for (regex, kind) in rules {
            for match in regex.matches(in: view.string, range: full) {
                guard !fences.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) else { continue }
                if [.strong, .emphasis, .link, .strike].contains(kind),
                   inline.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) { continue }
                spans.append(Span(range: match.range, kind: kind))
            }
        }
        spans += (inline + fences).map { Span(range: $0, kind: .code) }
        for span in spans {
            let color: NSColor
            switch span.kind {
            case .heading, .link: color = theme.blue
            case .strong: color = theme.orange
            case .emphasis: color = theme.violet
            case .code: color = theme.cyan
            case .quote: color = theme.green
            case .marker, .strike: color = theme.secondary
            }
            layout.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: span.range)
        }
        for range in inline {
            layout.addTemporaryAttribute(.backgroundColor, value: theme.chrome, forCharacterRange: range)
        }
        for block in blocks {
            if codeHighlighter.supports(language: block.language) {
                layout.addTemporaryAttribute(.foregroundColor, value: theme.text, forCharacterRange: block.contentRange)
            }
            for token in codeHighlighter.tokens(in: view.string, range: block.contentRange, language: block.language) {
                layout.addTemporaryAttribute(.foregroundColor, value: token.color, forCharacterRange: token.range)
            }
        }
        view.needsDisplay = true
    }

    static func containsFencedCode(at location: Int, in text: NSString, from start: Int = 0,
                                   indentation: Int = 0) -> Bool {
        fencedBlocks(in: text, from: start, through: location, indentation: indentation)
            .contains { NSLocationInRange(location, $0.range) }
    }

    static func mermaidBlock(in text: NSString, at cursor: Int) -> FencedBlock? {
        guard (0...text.length).contains(cursor),
              text.range(of: "mermaid", options: .caseInsensitive).location != NSNotFound else { return nil }
        let blocks = fencedBlocks(in: text, through: cursor, finishEnclosingBlock: true)
        guard let block = blocks.last, block.language == "mermaid" else { return nil }
        let atBlockEnd = cursor == text.length && cursor == NSMaxRange(block.range)
            && (!block.isClosed || text.lineRange(for: NSRange(location: cursor, length: 0)).location < cursor)
        guard NSLocationInRange(cursor, block.range) || atBlockEnd else { return nil }
        return block
    }

    private static func fencedBlocks(in text: NSString, from start: Int = 0, through limit: Int = Int.max,
                                     indentation: Int = 0, finishEnclosingBlock: Bool = false) -> [FencedBlock] {
        var result: [FencedBlock] = []
        var opening: (location: Int, marker: NSRange, contentStart: Int, character: Character, count: Int, language: String)?
        let indent = "^ {\(indentation),\(indentation + 3)}"
        let fenceStart = indentation == 0 ? Self.fenceStart : try! NSRegularExpression(pattern: indent + #"(`{3,}|~{3,})"#)
        var location = start
        while location < text.length, location <= limit || (finishEnclosingBlock && opening != nil) {
            let lineRange = text.lineRange(for: NSRange(location: location, length: 0))
            let line = text.substring(with: lineRange).trimmingCharacters(in: .newlines)
            let full = NSRange(location: 0, length: (line as NSString).length)
            if let start = opening {
                let pattern = indent + NSRegularExpression.escapedPattern(for: String(start.character)) +
                    "{\(start.count),}[ \\t]*$"
                if let regex = try? NSRegularExpression(pattern: pattern), regex.firstMatch(in: line, range: full) != nil {
                    result.append(FencedBlock(
                        range: NSRange(location: start.location, length: NSMaxRange(lineRange) - start.location),
                        openingMarkerRange: start.marker,
                        contentRange: NSRange(location: start.contentStart, length: lineRange.location - start.contentStart),
                        language: start.language, isClosed: true
                    ))
                    opening = nil
                }
            } else if let match = fenceStart.firstMatch(in: line, range: full) {
                let markerRange = match.range(at: 1)
                let marker = (line as NSString).substring(with: markerRange)
                let info = (line as NSString).substring(from: NSMaxRange(match.range))
                    .trimmingCharacters(in: .whitespaces).components(separatedBy: .whitespaces).first ?? ""
                let markerInText = NSRange(location: lineRange.location + markerRange.location, length: markerRange.length)
                opening = (lineRange.location, markerInText, NSMaxRange(lineRange), marker.first!, marker.count, info.lowercased())
            }
            location = NSMaxRange(lineRange)
        }
        if let start = opening {
            result.append(FencedBlock(
                range: NSRange(location: start.location, length: location - start.location),
                openingMarkerRange: start.marker,
                contentRange: NSRange(location: start.contentStart, length: location - start.contentStart),
                language: start.language, isClosed: false
            ))
        }
        return result
    }
}
