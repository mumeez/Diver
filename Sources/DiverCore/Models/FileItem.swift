import Foundation

public struct FileItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    public let size: Int64
    public let modified: Date?

    public var id: URL { url }
    public var name: String { url.lastPathComponent }

    public var kind: String {
        if isDirectory { return "Folder" }
        return url.pathExtension.isEmpty
            ? "Document"
            : url.pathExtension.uppercased() + " File"
    }
}
