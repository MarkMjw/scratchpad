import AppKit

/// Flat RTFD keeps literal Markdown and embedded image files in one atomic save.
public final class NoteStore {
    public let fileURL: URL

    public init(directory: URL? = nil) {
        let base = directory ?? FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        )[0].appendingPathComponent("Scratchpad", isDirectory: true)
        fileURL = base.appendingPathComponent("note.rtfd")
    }

    public func load() throws -> NSAttributedString {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return NSAttributedString(string: "")
        }
        let data = try Data(contentsOf: fileURL)
        return try NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtfd],
            documentAttributes: nil
        )
    }

    public func save(_ note: NSAttributedString) throws {
        let data = try note.data(
            from: NSRange(location: 0, length: note.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]
        )
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: fileURL, options: .atomic)
    }
}
