import Foundation

struct MarkdownListEdit {
    let replacements: [(range: NSRange, text: String)]
    let cursor: Int

    private struct Item {
        let indent: String
        let marker: String
        let number: Int?
        let numberRange: NSRange
        let prefixEnd: Int
        let contentIndent: Int
        let isTask: Bool

        var indentWidth: Int { MarkdownListEdit.indentWidth(indent) }
    }

    private static let marker = try! NSRegularExpression(pattern: #"^([ \t]*)(?:([0-9]{1,9})([.)])|([-+*]))([ \t]+|$)"#)
    private static let task = try! NSRegularExpression(pattern: #"\[[ xX]\](?:[ \t]+|$)"#)

    static func forReturn(in text: NSString, at cursor: Int) -> Self? {
        guard cursor > 0, cursor <= text.length else { return nil }
        let line = text.lineRange(for: NSRange(location: cursor, length: 0))
        let contents = text.paragraphContents(in: line)
        guard let item = item(in: text, contents: contents),
              cursor >= item.prefixEnd, cursor <= NSMaxRange(contents),
              !MarkdownHighlighter.containsFencedCode(at: line.location, in: text) else { return nil }
        if item.indentWidth >= 4 {
            guard let parent = parent(of: item, before: line.location, in: text),
                  !MarkdownHighlighter.containsFencedCode(at: line.location, in: text,
                      from: parent.contentStart, indentation: parent.contentIndent) else { return nil }
        }

        let body = text.substring(with: NSRange(location: item.prefixEnd, length: NSMaxRange(contents) - item.prefixEnd))
        let bareNumber = item.number != nil && item.prefixEnd == NSMaxRange(item.numberRange) + 1
        if body.trimmingCharacters(in: .whitespaces).isEmpty, !bareNumber {
            return Self(replacements: [(contents, "")], cursor: contents.location)
        }

        let lineEnding = NSRange(location: NSMaxRange(contents), length: NSMaxRange(line) - NSMaxRange(contents))
        let newline = lineEnding.length == 0 ? "\n" : text.substring(with: lineEnding)
        guard item.number != 999_999_999 else { return nil }
        let nextNumber = item.number.map { String($0 + 1) } ?? ""
        let prefix = newline + item.indent + nextNumber + item.marker + (item.isTask ? " [ ] " : " ")
        var replacements = [(range: NSRange(location: cursor, length: 0), text: prefix)]

        if let number = item.number {
            var expected = number + 1
            var location = NSMaxRange(line)
            while location < text.length, expected < 999_999_999 {
                let following = text.lineRange(for: NSRange(location: location, length: 0))
                let contents = text.paragraphContents(in: following)
                let rawLine = text.substring(with: contents)
                location = NSMaxRange(following)
                if rawLine.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                if indentWidth(rawLine) >= item.contentIndent { continue }
                guard let sibling = self.item(in: text, contents: contents),
                      sibling.indentWidth == item.indentWidth, sibling.marker == item.marker,
                      sibling.number == expected else { break }
                replacements.append((sibling.numberRange, String(expected + 1)))
                expected += 1
            }
        }

        return Self(replacements: replacements, cursor: cursor + (prefix as NSString).length)
    }

    private static func item(in text: NSString, contents: NSRange) -> Item? {
        let line = text.substring(with: contents) as NSString
        let full = NSRange(location: 0, length: line.length)
        guard let match = marker.firstMatch(in: line as String, range: full) else { return nil }
        let digits = match.range(at: 2)
        let number = digits.location == NSNotFound ? nil : Int(line.substring(with: digits))
        let spaces = match.range(at: 5).length
        guard number != nil || spaces > 0 else { return nil }
        let symbol = line.substring(with: match.range(at: number == nil ? 4 : 3))
        let markerEnd = NSMaxRange(match.range)
        let taskRange = NSRange(location: markerEnd, length: line.length - markerEnd)
        let taskMatch = task.firstMatch(in: line as String, options: .anchored, range: taskRange)
        let indent = line.substring(with: match.range(at: 1))
        let markerWidth = indentWidth(indent) + digits.length + 1
        let padding = indentWidth(line.substring(with: match.range(at: 5)), startingAt: markerWidth)
        return Item(indent: indent, marker: symbol, number: number,
            numberRange: NSRange(location: contents.location + (number == nil ? 0 : digits.location), length: digits.length),
            prefixEnd: contents.location + (taskMatch.map { NSMaxRange($0.range) } ?? markerEnd),
            contentIndent: markerWidth + ((1...4).contains(padding) ? padding : 1), isTask: taskMatch != nil)
    }

    private static func parent(of item: Item, before lineStart: Int, in text: NSString)
        -> (contentStart: Int, contentIndent: Int)? {
        var location = lineStart
        while location > 0 {
            let previous = text.lineRange(for: NSRange(location: location - 1, length: 0))
            let contents = text.paragraphContents(in: previous)
            let rawLine = text.substring(with: contents)
            location = previous.location
            if rawLine.trimmingCharacters(in: .whitespaces).isEmpty || indentWidth(rawLine) >= item.indentWidth { continue }
            guard let parent = self.item(in: text, contents: contents),
                  (parent.contentIndent..<parent.contentIndent + 4).contains(item.indentWidth) else { return nil }
            return (NSMaxRange(previous), parent.contentIndent)
        }
        return nil
    }

    private static func indentWidth(_ line: String, startingAt column: Int = 0) -> Int {
        var width = column
        for character in line {
            if character == " " { width += 1 }
            else if character == "\t" { width += 4 - width % 4 }
            else { break }
        }
        return width - column
    }
}

private extension NSString {
    func paragraphContents(in line: NSRange) -> NSRange {
        var end = 0
        getLineStart(nil, end: nil, contentsEnd: &end, for: NSRange(location: line.location, length: 0))
        return NSRange(location: line.location, length: end - line.location)
    }
}
