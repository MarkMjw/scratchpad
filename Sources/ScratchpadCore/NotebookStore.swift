import AppKit

public struct NoteTab {
    public let id: UUID
    public var name: String
    public var content: NSAttributedString

    public init(id: UUID = UUID(), name: String = "default", content: NSAttributedString = NSAttributedString(string: "")) {
        self.id = id
        self.name = name
        self.content = content
    }
}

public struct Notebook {
    public var tabs: [NoteTab]
    public var selectedID: UUID

    public init(tab: NoteTab = NoteTab()) {
        tabs = [tab]
        selectedID = tab.id
    }

    @discardableResult
    public mutating func addTab() -> UUID {
        let tab = NoteTab()
        tabs.append(tab)
        selectedID = tab.id
        return tab.id
    }

    public mutating func removeTab(id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs.remove(at: index)
        if tabs.isEmpty {
            self = Notebook()
        } else if selectedID == id {
            selectedID = tabs[min(index, tabs.count - 1)].id
        }
    }
}

/// Store all tabs and their Flat RTFD attachments in one atomic binary plist.
/// A failed write leaves the complete previous notebook intact.
public final class NotebookStore {
    public let fileURL: URL
    private let legacyStore: NoteStore

    public init(legacyStore: NoteStore) {
        self.legacyStore = legacyStore
        fileURL = legacyStore.fileURL.deletingLastPathComponent().appendingPathComponent("tabs.plist")
    }

    public func load() throws -> Notebook {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return Notebook(tab: NoteTab(content: try legacyStore.load()))
        }
        let archive = try PropertyListDecoder().decode(Archive.self, from: Data(contentsOf: fileURL))
        guard archive.version == 1, !archive.tabs.isEmpty,
              Set(archive.tabs.map(\.id)).count == archive.tabs.count,
              archive.tabs.contains(where: { $0.id == archive.selectedID }),
              archive.tabs.allSatisfy({ !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw StoreError.invalidArchive
        }
        let tabs = try archive.tabs.map { record in
            NoteTab(id: record.id, name: record.name, content: try NSAttributedString(
                data: record.content, options: [.documentType: NSAttributedString.DocumentType.rtfd],
                documentAttributes: nil
            ))
        }
        var notebook = Notebook(tab: tabs[0])
        notebook.tabs = tabs
        notebook.selectedID = archive.selectedID
        return notebook
    }

    public func save(_ notebook: Notebook) throws {
        guard !notebook.tabs.isEmpty, Set(notebook.tabs.map(\.id)).count == notebook.tabs.count,
              notebook.tabs.contains(where: { $0.id == notebook.selectedID }),
              notebook.tabs.allSatisfy({ !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw StoreError.invalidArchive
        }
        let tabs = try notebook.tabs.map { tab in
            Record(id: tab.id, name: tab.name, content: try tab.content.data(
                from: NSRange(location: 0, length: tab.content.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]
            ))
        }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(Archive(version: 1, tabs: tabs, selectedID: notebook.selectedID))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    private struct Archive: Codable {
        let version: Int
        let tabs: [Record]
        let selectedID: UUID
    }

    private struct Record: Codable {
        let id: UUID
        let name: String
        let content: Data
    }

    private enum StoreError: LocalizedError {
        case invalidArchive
        var errorDescription: String? { "Tab 数据无效，原文件已保留。" }
    }
}
