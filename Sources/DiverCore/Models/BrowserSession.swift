import Foundation
import Combine

/// Per-pane navigation state: current folder plus a linear back/forward history.
@MainActor
public final class BrowserSession: ObservableObject {
    @Published public var store: DirectoryStore
    @Published public private(set) var history: [URL]
    @Published public private(set) var historyIndex: Int

    private var storeCancellable: AnyCancellable?

    public init(url: URL = FileManager.default.homeDirectoryForCurrentUser) {
        let store = DirectoryStore(url: url)
        self.store = store
        self.history = [url]
        self.historyIndex = 0
        self.storeCancellable = store.objectWillChange.sink { [weak self] _ in
            MainActor.assumeIsolated {
                self?.objectWillChange.send()
            }
        }
    }

    public var canGoBack: Bool { historyIndex > 0 }
    public var canGoForward: Bool { historyIndex < history.count - 1 }

    public func navigate(to url: URL) {
        var destination = url
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
           !isDirectory.boolValue {
            destination = url.deletingLastPathComponent()
        }
        guard destination != store.url else { return }
        if historyIndex < history.count - 1 {
            history.removeSubrange((historyIndex + 1)...)
        }
        if history.last != destination {
            history.append(destination)
        }
        historyIndex = history.count - 1
        store.url = destination
    }

    public func goBack() {
        guard canGoBack else { return }
        historyIndex -= 1
        store.url = history[historyIndex]
    }

    public func goForward() {
        guard canGoForward else { return }
        historyIndex += 1
        store.url = history[historyIndex]
    }

    public func goUp() {
        navigate(to: store.url.deletingLastPathComponent())
    }

    public func goHome() {
        navigate(to: FileManager.default.homeDirectoryForCurrentUser)
    }
}
