import SwiftUI
import Observation
import AppKit

enum LayoutMode: String, CaseIterable, Identifiable {
    case tile = "Dwindle"
    case scroll = "Scroll"
    case float = "Float"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .tile: return "square.split.2x2"
        case .scroll: return "rectangle.split.3x1"
        case .float: return "macwindow.on.rectangle"
        }
    }

    var configKey: String {
        rawValue.lowercased()
    }
}

enum SplitAxis {
    case horizontal
    case vertical
}

enum NavigationDirection: String, CaseIterable {
    case left
    case right
    case up
    case down

    var title: String {
        switch self {
        case .left: return "Left"
        case .right: return "Right"
        case .up: return "Up"
        case .down: return "Down"
        }
    }

    var arrowSymbol: String {
        switch self {
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        }
    }
}

enum ViewMode: String, CaseIterable {
    case grid
    case list
}

enum FloatResizeEdge: CaseIterable {
    case left
    case right
    case bottom
    case bottomLeft
    case bottomRight
}

@Observable
final class PaneState: Identifiable {
    let id = UUID()
    var currentURL: URL
    var history: [URL]
    var historyIndex: Int
    var items: [FileItem] = []
    var loadError: String?
    var isLoading: Bool = false
    var selectedIDs: Set<URL> = []
    var lastSelectedURL: URL?
    var selectionAnchorURL: URL?
    var viewMode: ViewMode = .grid
    var searchQuery: String = ""

    var floatFrame: CGRect
    var zIndex: Double
    var scrollWidth: CGFloat = 460

    @ObservationIgnored private let watcher = DirectoryWatcher()
    @ObservationIgnored private var activeShowHidden = false
    @ObservationIgnored private var activeSortOrder: SortOrder = .name
    @ObservationIgnored private var activeSortAscending = true
    @ObservationIgnored private var loadGeneration: UInt64 = 0

    init(
        url: URL,
        showHidden: Bool = false,
        sortBy: SortOrder = .name,
        ascending: Bool = true,
        floatFrame: CGRect = CGRect(x: 36, y: 36, width: 520, height: 420),
        zIndex: Double = 1
    ) {
        self.currentURL = url
        self.history = [url]
        self.historyIndex = 0
        self.floatFrame = floatFrame
        self.zIndex = zIndex
        reload(showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    var canGoBack: Bool { historyIndex > 0 }
    var canGoForward: Bool { historyIndex < history.count - 1 }

    var filteredItems: [FileItem] {
        guard !searchQuery.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(searchQuery) }
    }

    var primarySelectedItem: FileItem? {
        if let last = lastSelectedURL,
           selectedIDs.contains(last),
           let match = filteredItems.first(where: { $0.url == last }) {
            return match
        }
        return filteredItems.first(where: { selectedIDs.contains($0.url) })
    }

    var selectedItems: [FileItem] {
        filteredItems.filter { selectedIDs.contains($0.url) }
    }

    func select(item: FileItem, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) {
        let isCommand = modifiers.contains(.command)
        let isShift = modifiers.contains(.shift)

        if isShift {
            let list = filteredItems
            if let anchor = selectionAnchorURL ?? lastSelectedURL,
               let startIdx = list.firstIndex(where: { $0.url == anchor }),
               let endIdx = list.firstIndex(where: { $0.url == item.url }) {
                let range = min(startIdx, endIdx)...max(startIdx, endIdx)
                let rangeURLs = Set(list[range].map(\.url))
                if isCommand {
                    selectedIDs.formUnion(rangeURLs)
                } else {
                    selectedIDs = rangeURLs
                }
                selectionAnchorURL = anchor
                lastSelectedURL = item.url
            } else {
                selectedIDs = [item.url]
                selectionAnchorURL = item.url
                lastSelectedURL = item.url
            }
        } else if isCommand {
            if selectedIDs.contains(item.url) {
                selectedIDs.remove(item.url)
                if lastSelectedURL == item.url {
                    lastSelectedURL = selectedIDs.first
                }
                if selectionAnchorURL == item.url {
                    selectionAnchorURL = lastSelectedURL
                }
            } else {
                selectedIDs.insert(item.url)
                selectionAnchorURL = item.url
                lastSelectedURL = item.url
            }
        } else {
            selectedIDs = [item.url]
            selectionAnchorURL = item.url
            lastSelectedURL = item.url
        }
    }

    func clearSelection() {
        selectedIDs.removeAll()
        lastSelectedURL = nil
        selectionAnchorURL = nil
    }

    static func urlsIntersecting(rect: CGRect, itemFrames: [URL: CGRect]) -> Set<URL> {
        let normalized = rect.standardized
        guard normalized.width > 0 || normalized.height > 0 else { return [] }
        var hits = Set<URL>()
        for (url, frame) in itemFrames where frame.intersects(normalized) {
            hits.insert(url)
        }
        return hits
    }

    func applyMarqueeSelection(
        rect: CGRect,
        itemFrames: [URL: CGRect],
        baseSelection: Set<URL>,
        additive: Bool,
        toggle: Bool
    ) {
        let hits = Self.urlsIntersecting(rect: rect, itemFrames: itemFrames)
        let nextSelection: Set<URL>
        if toggle {
            nextSelection = baseSelection.symmetricDifference(hits)
        } else if additive {
            nextSelection = baseSelection.union(hits)
        } else {
            nextSelection = hits
        }
        selectedIDs = nextSelection
        if let firstHit = filteredItems.first(where: { nextSelection.contains($0.url) })?.url {
            lastSelectedURL = firstHit
            if selectionAnchorURL == nil || !nextSelection.contains(selectionAnchorURL!) {
                selectionAnchorURL = firstHit
            }
        } else {
            lastSelectedURL = nil
            selectionAnchorURL = nil
        }
    }

    func selectAll() {
        selectedIDs = Set(filteredItems.map(\.url))
        lastSelectedURL = filteredItems.first?.url
        selectionAnchorURL = filteredItems.first?.url
    }

    func moveSelection(delta: Int, extending: Bool = false) {
        let list = filteredItems
        guard !list.isEmpty else { return }
        if let current = primarySelectedItem,
           let idx = list.firstIndex(where: { $0.url == current.url }) {
            let nextIdx = min(max(idx + delta, 0), list.count - 1)
            let next = list[nextIdx]
            if extending {
                let anchor = selectionAnchorURL ?? current.url
                if let anchorIdx = list.firstIndex(where: { $0.url == anchor }) {
                    let range = min(anchorIdx, nextIdx)...max(anchorIdx, nextIdx)
                    selectedIDs = Set(list[range].map(\.url))
                    selectionAnchorURL = anchor
                } else {
                    selectedIDs.insert(next.url)
                    selectionAnchorURL = current.url
                }
                lastSelectedURL = next.url
            } else {
                selectedIDs = [next.url]
                selectionAnchorURL = next.url
                lastSelectedURL = next.url
            }
        } else {
            let first = delta >= 0 ? list[0] : list[list.count - 1]
            selectedIDs = [first.url]
            selectionAnchorURL = first.url
            lastSelectedURL = first.url
        }
    }

    func navigate(
        to url: URL,
        showHidden: Bool,
        sortBy: SortOrder = .name,
        ascending: Bool = true
    ) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir),
              isDir.boolValue else { return }

        if historyIndex < history.count - 1 {
            history.removeSubrange((historyIndex + 1)...)
        }
        history.append(url)
        historyIndex = history.count - 1
        currentURL = url
        selectedIDs.removeAll()
        lastSelectedURL = nil
        selectionAnchorURL = nil
        searchQuery = ""
        reload(showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    func goToParent(showHidden: Bool, sortBy: SortOrder = .name, ascending: Bool = true) {
        let parent = currentURL.deletingLastPathComponent()
        guard parent.standardizedFileURL != currentURL.standardizedFileURL else { return }
        navigate(to: parent, showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    func goBack(showHidden: Bool, sortBy: SortOrder = .name, ascending: Bool = true) {
        guard canGoBack else { return }
        historyIndex -= 1
        currentURL = history[historyIndex]
        selectedIDs.removeAll()
        lastSelectedURL = nil
        selectionAnchorURL = nil
        reload(showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    func goForward(showHidden: Bool, sortBy: SortOrder = .name, ascending: Bool = true) {
        guard canGoForward else { return }
        historyIndex += 1
        currentURL = history[historyIndex]
        selectedIDs.removeAll()
        lastSelectedURL = nil
        selectionAnchorURL = nil
        reload(showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    func reload(showHidden: Bool, sortBy: SortOrder = .name, ascending: Bool = true) {
        activeShowHidden = showHidden
        activeSortOrder = sortBy
        activeSortAscending = ascending
        loadGeneration &+= 1
        let gen = loadGeneration
        let targetURL = currentURL
        isLoading = true

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = FileOps.loadDirectoryResult(
                at: targetURL,
                showHidden: showHidden,
                sortBy: sortBy,
                ascending: ascending
            )
            DispatchQueue.main.async { [weak self] in
                guard let self, self.loadGeneration == gen, self.currentURL == targetURL else { return }
                self.isLoading = false
                switch result {
                case .success(let loaded):
                    self.items = loaded
                    self.loadError = nil
                case .failure(let error):
                    self.items = []
                    self.loadError = error.localizedDescription
                }
                let validURLs = Set(self.items.map(\.url))
                self.selectedIDs = self.selectedIDs.intersection(validURLs)
                if let last = self.lastSelectedURL, !validURLs.contains(last) {
                    self.lastSelectedURL = self.selectedIDs.first
                }
                if let anchor = self.selectionAnchorURL, !validURLs.contains(anchor) {
                    self.selectionAnchorURL = self.lastSelectedURL
                }
            }
        }

        startWatching()
    }

    private func startWatching() {
        let urlToWatch = currentURL
        watcher.watch(url: urlToWatch) { [weak self] in
            guard let self, self.currentURL == urlToWatch else { return }
            self.loadGeneration &+= 1
            let gen = self.loadGeneration
            let showHidden = self.activeShowHidden
            let sortBy = self.activeSortOrder
            let ascending = self.activeSortAscending

            DispatchQueue.global(qos: .utility).async { [weak self] in
                let result = FileOps.loadDirectoryResult(
                    at: urlToWatch,
                    showHidden: showHidden,
                    sortBy: sortBy,
                    ascending: ascending
                )
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.loadGeneration == gen, self.currentURL == urlToWatch else { return }
                    switch result {
                    case .success(let loaded):
                        self.items = loaded
                        self.loadError = nil
                    case .failure(let error):
                        self.items = []
                        self.loadError = error.localizedDescription
                    }
                    let validURLs = Set(self.items.map(\.url))
                    self.selectedIDs = self.selectedIDs.intersection(validURLs)
                    if let last = self.lastSelectedURL, !validURLs.contains(last) {
                        self.lastSelectedURL = self.selectedIDs.first
                    }
                    if let anchor = self.selectionAnchorURL, !validURLs.contains(anchor) {
                        self.selectionAnchorURL = self.lastSelectedURL
                    }
                }
            }
        }
    }

    func stopWatching() {
        watcher.stop()
    }

    static func movedFloatFrame(
        start: CGRect,
        translation: CGSize,
        workspaceSize: CGSize
    ) -> CGRect {
        let maxX = max(0, workspaceSize.width - 80)
        let maxY = max(0, workspaceSize.height - 40)
        let nextX = min(max(0, start.origin.x + translation.width), maxX)
        let nextY = min(max(0, start.origin.y + translation.height), maxY)
        return CGRect(x: nextX, y: nextY, width: start.width, height: start.height)
    }

    static func resizedFloatFrame(
        start: CGRect,
        edge: FloatResizeEdge,
        translation: CGSize,
        workspaceSize: CGSize,
        minSize: CGSize = CGSize(width: 280, height: 220)
    ) -> CGRect {
        var x = start.origin.x
        let y = start.origin.y
        var w = start.size.width
        var h = start.size.height

        switch edge {
        case .right, .bottomRight:
            let maxW = max(minSize.width, workspaceSize.width - x)
            w = min(max(minSize.width, start.width + translation.width), maxW)
        case .left, .bottomLeft:
            let rightEdge = start.maxX
            let clampedX = min(max(0, start.origin.x + translation.width), rightEdge - minSize.width)
            x = clampedX
            w = rightEdge - clampedX
        case .bottom:
            break
        }

        switch edge {
        case .bottom, .bottomRight, .bottomLeft:
            let maxH = max(minSize.height, workspaceSize.height - y)
            h = min(max(minSize.height, start.height + translation.height), maxH)
        case .left, .right:
            break
        }

        return CGRect(x: x, y: y, width: w, height: h)
    }
}

indirect enum TileNode: Identifiable {
    case leaf(PaneState)
    case split(id: UUID, axis: SplitAxis, ratio: CGFloat, first: TileNode, second: TileNode)

    var id: UUID {
        switch self {
        case .leaf(let pane): return pane.id
        case .split(let id, _, _, _, _): return id
        }
    }

    var allPanes: [PaneState] {
        switch self {
        case .leaf(let pane): return [pane]
        case .split(_, _, _, let first, let second):
            return first.allPanes + second.allPanes
        }
    }

    func splitting(paneID: UUID, axis: SplitAxis, newPane: PaneState) -> TileNode {
        switch self {
        case .leaf(let pane):
            if pane.id == paneID {
                return .split(id: UUID(), axis: axis, ratio: 0.5, first: .leaf(pane), second: .leaf(newPane))
            }
            return self
        case .split(let id, let existingAxis, let ratio, let first, let second):
            return .split(
                id: id,
                axis: existingAxis,
                ratio: ratio,
                first: first.splitting(paneID: paneID, axis: axis, newPane: newPane),
                second: second.splitting(paneID: paneID, axis: axis, newPane: newPane)
            )
        }
    }

    func removing(paneID: UUID) -> TileNode? {
        switch self {
        case .leaf(let pane):
            return pane.id == paneID ? nil : self
        case .split(let id, let axis, let ratio, let first, let second):
            let newFirst = first.removing(paneID: paneID)
            let newSecond = second.removing(paneID: paneID)
            switch (newFirst, newSecond) {
            case (nil, nil): return nil
            case (let remaining?, nil): return remaining
            case (nil, let remaining?): return remaining
            case (let f?, let s?):
                return .split(id: id, axis: axis, ratio: ratio, first: f, second: s)
            }
        }
    }

    func updatingRatio(splitID: UUID, newRatio: CGFloat) -> TileNode {
        switch self {
        case .leaf:
            return self
        case .split(let id, let axis, let ratio, let first, let second):
            let clamped = min(max(newRatio, 0.15), 0.85)
            return .split(
                id: id,
                axis: axis,
                ratio: id == splitID ? clamped : ratio,
                first: first.updatingRatio(splitID: splitID, newRatio: newRatio),
                second: second.updatingRatio(splitID: splitID, newRatio: newRatio)
            )
        }
    }

    func contains(paneID: UUID) -> Bool {
        switch self {
        case .leaf(let pane): return pane.id == paneID
        case .split(_, _, _, let first, let second):
            return first.contains(paneID: paneID) || second.contains(paneID: paneID)
        }
    }

    /// Returns the split axis of the immediate parent `.split` node containing `paneID`.
    func parentSplitAxis(for paneID: UUID, currentParentAxis: SplitAxis? = nil) -> SplitAxis? {
        switch self {
        case .leaf(let pane):
            return pane.id == paneID ? currentParentAxis : nil
        case .split(_, let axis, _, let first, let second):
            if let found = first.parentSplitAxis(for: paneID, currentParentAxis: axis) {
                return found
            }
            return second.parentSplitAxis(for: paneID, currentParentAxis: axis)
        }
    }

    /// Toggles the split axis (horizontal <-> vertical) of the immediate parent split containing `paneID` (Hyprland `togglesplit`).
    func togglingParentSplitAxis(for paneID: UUID) -> TileNode {
        switch self {
        case .leaf:
            return self
        case .split(let id, let axis, let ratio, let first, let second):
            let isDirectChild: Bool = {
                if case .leaf(let p) = first, p.id == paneID { return true }
                if case .leaf(let p) = second, p.id == paneID { return true }
                return false
            }()
            if isDirectChild {
                let flipped: SplitAxis = axis == .horizontal ? .vertical : .horizontal
                return .split(id: id, axis: flipped, ratio: ratio, first: first, second: second)
            }
            return .split(
                id: id,
                axis: axis,
                ratio: ratio,
                first: first.togglingParentSplitAxis(for: paneID),
                second: second.togglingParentSplitAxis(for: paneID)
            )
        }
    }

    /// Computes each leaf pane's layout rectangle within `bounds` using the tree's split ratios.
    func layoutRects(in bounds: CGRect) -> [UUID: CGRect] {
        switch self {
        case .leaf(let pane):
            return [pane.id: bounds]
        case .split(_, let axis, let ratio, let first, let second):
            let firstRect: CGRect
            let secondRect: CGRect
            switch axis {
            case .horizontal:
                let w1 = bounds.width * ratio
                firstRect = CGRect(x: bounds.minX, y: bounds.minY, width: w1, height: bounds.height)
                secondRect = CGRect(x: bounds.minX + w1, y: bounds.minY, width: bounds.width - w1, height: bounds.height)
            case .vertical:
                let h1 = bounds.height * ratio
                firstRect = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: h1)
                secondRect = CGRect(x: bounds.minX, y: bounds.minY + h1, width: bounds.width, height: bounds.height - h1)
            }
            var merged = first.layoutRects(in: firstRect)
            for (k, v) in second.layoutRects(in: secondRect) {
                merged[k] = v
            }
            return merged
        }
    }

    /// Swaps two leaf panes in place while preserving split axes and ratios.
    func swapping(paneID a: UUID, with b: UUID) -> TileNode {
        guard a != b else { return self }
        let panes = allPanes
        guard let paneA = panes.first(where: { $0.id == a }),
              let paneB = panes.first(where: { $0.id == b }) else {
            return self
        }
        return replacingLeaves(aID: a, withA: paneB, bID: b, withB: paneA)
    }

    private func replacingLeaves(aID: UUID, withA: PaneState, bID: UUID, withB: PaneState) -> TileNode {
        switch self {
        case .leaf(let pane):
            if pane.id == aID { return .leaf(withA) }
            if pane.id == bID { return .leaf(withB) }
            return self
        case .split(let id, let axis, let ratio, let first, let second):
            return .split(
                id: id,
                axis: axis,
                ratio: ratio,
                first: first.replacingLeaves(aID: aID, withA: withA, bID: bID, withB: withB),
                second: second.replacingLeaves(aID: aID, withA: withA, bID: bID, withB: withB)
            )
        }
    }
}

@Observable
final class DiverStore {
    var root: TileNode
    var focusedPaneID: UUID
    var zoomedPaneID: UUID?
    var paneSizes: [UUID: CGSize] = [:]
    var layoutMode: LayoutMode
    private var topZIndex: Double = 1

    var theme: DiverTheme
    var appIcon: AppIconVariant
    var iconStyle: IconStyle
    var iconSize: CGFloat
    var defaultViewMode: ViewMode
    var startupSpaces: Int
    var startupPath: String
    var windowOpacity: Double
    var showSidebar: Bool
    var showHiddenFiles: Bool
    var showPreview: Bool
    var showThumbnails: Bool
    var sortOrder: SortOrder
    var sortAscending: Bool
    var returnKeyRenames: Bool
    var terminalApp: String
    var pinnedFolders: [URL]

    var isEditingPath: Bool = false
    var focusFilterTrigger: Int = 0
    var showCommandPalette: Bool = false
    var showSettings: Bool = false
    var renamingURL: URL?
    var renamingPaneID: UUID?
    var renameDraft: String = ""

    var clipboardURLs: [URL] = []
    var clipboardIsCut: Bool = false
    var recentDirectories: [URL] = []
    var mountedVolumes: [URL] = []

    var toastMessage: String?
    var toastIsError: Bool = false

    var activeOperation: ActiveFileOperation?
    var pendingConflict: FileConflictPrompt?
    var undoStack = FileUndoStack()

    @ObservationIgnored private var activeOperationTask: Task<Void, Never>?
    @ObservationIgnored private var conflictContinuation: CheckedContinuation<ConflictDecision, Never>?
    @ObservationIgnored private var lastPasteboardChangeCount: Int = -1
    @ObservationIgnored private var pendingConfigSave: DispatchWorkItem?
    @ObservationIgnored private var pendingToastDismiss: DispatchWorkItem?
    @ObservationIgnored private var volumeObservers: [NSObjectProtocol] = []

    init() {
        let cfg = DiverConfig.load()
        let loadedTheme = DiverTheme.find(id: cfg.themeID) ?? .abyssalDiver
        let loadedIconStyle = DiverConfig.iconStyle(from: cfg.iconStyleKey)
        let loadedAppIcon = AppIconVariant.find(id: cfg.appIconKey) ?? .maskDark
        let loadedLayout = DiverConfig.layoutMode(from: cfg.layoutModeKey)
        let loadedViewMode = DiverConfig.viewMode(from: cfg.defaultViewModeKey)
        let loadedSort = DiverConfig.sortOrder(from: cfg.sortKey)

        self.theme = loadedTheme
        self.appIcon = loadedAppIcon
        self.iconStyle = loadedIconStyle
        self.iconSize = cfg.iconSize
        self.layoutMode = loadedLayout
        self.defaultViewMode = loadedViewMode
        self.startupSpaces = min(max(cfg.startupSpaces, 1), 4)
        self.startupPath = cfg.startupPath
        self.windowOpacity = cfg.windowOpacity
        self.showSidebar = cfg.showSidebar
        self.showHiddenFiles = cfg.showHiddenFiles
        self.showPreview = cfg.showPreview
        self.showThumbnails = cfg.showThumbnails
        self.sortOrder = loadedSort
        self.sortAscending = cfg.sortAscending
        self.returnKeyRenames = cfg.returnKeyRenames
        self.terminalApp = cfg.terminalApp
        self.pinnedFolders = cfg.pinnedPaths.compactMap { raw in
            let expanded = (raw as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded)
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue ? url : nil
        }

        let startURL = DiverConfig.resolvedURL(from: cfg.startupPath)
        let initialPane = PaneState(
            url: startURL,
            showHidden: cfg.showHiddenFiles,
            sortBy: loadedSort,
            ascending: cfg.sortAscending
        )
        initialPane.viewMode = loadedViewMode
        self.root = .leaf(initialPane)
        self.focusedPaneID = initialPane.id
        self.recentDirectories = [startURL]

        // Spawn configured startup spaces (1..4) in Dwindle / Scroll / Float!
        if self.startupSpaces > 1 {
            for _ in 1..<self.startupSpaces {
                self.addSpace()
            }
            self.focusPane(initialPane.id)
        }

        self.mountedVolumes = FileOps.mountedVolumes()
        self.observeMountedVolumes()
    }

    deinit {
        activeOperationTask?.cancel()
        if let cont = conflictContinuation {
            conflictContinuation = nil
            cont.resume(returning: ConflictDecision(.cancel))
        }
        pendingConfigSave?.cancel()
        pendingToastDismiss?.cancel()
        for token in volumeObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
    }

    private func observeMountedVolumes() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didMountNotification,
            NSWorkspace.didUnmountNotification,
            NSWorkspace.didRenameVolumeNotification
        ]
        volumeObservers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.mountedVolumes = FileOps.mountedVolumes()
            }
        }
    }

    func showToast(_ message: String, isError: Bool = false) {
        pendingToastDismiss?.cancel()
        toastMessage = message
        toastIsError = isError
        let work = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        pendingToastDismiss = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (isError ? 4.0 : 2.2), execute: work)
    }

    func scheduleSaveConfig(delay: TimeInterval = 0.25) {
        pendingConfigSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveConfig()
        }
        pendingConfigSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    var focusedPane: PaneState {
        root.allPanes.first(where: { $0.id == focusedPaneID }) ?? root.allPanes[0]
    }

    var zoomedPane: PaneState? {
        guard let id = zoomedPaneID else { return nil }
        return root.allPanes.first(where: { $0.id == id })
    }

    var paneCount: Int {
        root.allPanes.count
    }

    func saveConfig() {
        let homePath = FileManager.default.homeDirectoryForCurrentUser.path
        let cfg = DiverConfig(
            themeID: theme.id,
            iconStyleKey: DiverConfig.key(for: iconStyle),
            iconSize: iconSize,
            appIconKey: appIcon.rawValue,
            layoutModeKey: layoutMode.configKey,
            defaultViewModeKey: defaultViewMode.rawValue,
            startupSpaces: startupSpaces,
            startupPath: startupPath,
            windowOpacity: windowOpacity,
            showSidebar: showSidebar,
            showHiddenFiles: showHiddenFiles,
            showPreview: showPreview,
            showThumbnails: showThumbnails,
            sortKey: sortOrder.configKey,
            sortAscending: sortAscending,
            returnKeyRenames: returnKeyRenames,
            terminalApp: terminalApp,
            pinnedPaths: pinnedFolders.map { url in
                if url.path.hasPrefix(homePath) {
                    return "~" + url.path.dropFirst(homePath.count)
                }
                return url.path
            }
        )
        cfg.save()
    }

    func gridColumnCount(for pane: PaneState) -> Int {
        guard pane.viewMode == .grid, let size = paneSizes[pane.id], size.width > 0 else { return 1 }
        // Matches FilePaneView grid: .padding(10), spacing: 10, minimum: iconSize + 36
        let available = max(1, size.width - 20)
        let minItemWidth = iconSize + 36
        let spacing: CGFloat = 10
        let cols = Int(floor((available + spacing) / (minItemWidth + spacing)))
        return max(1, cols)
    }

    func reloadConfig(notify: Bool = false) {
        let cfg = DiverConfig.load()
        theme = DiverTheme.find(id: cfg.themeID) ?? .abyssalDiver
        appIcon = AppIconVariant.find(id: cfg.appIconKey) ?? .maskDark
        appIcon.applyToDock()
        iconStyle = DiverConfig.iconStyle(from: cfg.iconStyleKey)
        iconSize = cfg.iconSize
        layoutMode = DiverConfig.layoutMode(from: cfg.layoutModeKey)
        defaultViewMode = DiverConfig.viewMode(from: cfg.defaultViewModeKey)
        startupSpaces = min(max(cfg.startupSpaces, 1), 4)
        startupPath = cfg.startupPath
        windowOpacity = cfg.windowOpacity
        showSidebar = cfg.showSidebar
        showHiddenFiles = cfg.showHiddenFiles
        showPreview = cfg.showPreview
        showThumbnails = cfg.showThumbnails
        sortOrder = DiverConfig.sortOrder(from: cfg.sortKey)
        sortAscending = cfg.sortAscending
        returnKeyRenames = cfg.returnKeyRenames
        terminalApp = cfg.terminalApp
        pinnedFolders = cfg.pinnedPaths.compactMap { raw in
            let expanded = (raw as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded)
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue ? url : nil
        }
        reloadAllPanes()
        if notify {
            showToast("Reloaded ~/.config/diver/config")
        }
    }

    func resetToDefaults() {
        let defaults = DiverConfig()
        defaults.save()
        reloadConfig()
    }

    func setTheme(_ newTheme: DiverTheme) {
        theme = newTheme
        saveConfig()
    }

    func setAppIcon(_ variant: AppIconVariant) {
        appIcon = variant
        variant.applyToDock()
        saveConfig()
    }

    func setLayoutMode(_ mode: LayoutMode) {
        layoutMode = mode
        zoomedPaneID = nil
        saveConfig()
    }

    func toggleZoomActivePane() {
        guard paneCount > 1 else {
            zoomedPaneID = nil
            return
        }
        if zoomedPaneID == focusedPaneID {
            zoomedPaneID = nil
        } else {
            zoomedPaneID = focusedPaneID
        }
    }

    func adjustFocusedScrollWidth(delta: CGFloat) {
        setScrollWidth(for: focusedPane.id, width: focusedPane.scrollWidth + delta)
    }

    func setScrollWidth(for paneID: UUID, width: CGFloat) {
        guard let pane = root.allPanes.first(where: { $0.id == paneID }) else { return }
        pane.scrollWidth = min(max(width, 280), 960)
    }

    func navigate(_ pane: PaneState, to url: URL) {
        pane.navigate(to: url, showHidden: showHiddenFiles, sortBy: sortOrder, ascending: sortAscending)
        recordRecentDirectory(pane.currentURL)
    }

    func navigateFocused(to url: URL) {
        navigate(focusedPane, to: url)
    }

    func recordRecentDirectory(_ url: URL) {
        let std = url.standardizedFileURL
        recentDirectories.removeAll { $0.standardizedFileURL == std }
        recentDirectories.insert(std, at: 0)
        if recentDirectories.count > 25 {
            recentDirectories.removeLast(recentDirectories.count - 25)
        }
    }

    func focusPane(_ id: UUID) {
        focusedPaneID = id
        if let pane = root.allPanes.first(where: { $0.id == id }) {
            topZIndex += 1
            pane.zIndex = topZIndex
        }
    }

    func resolveNewSpaceURL(explicitURL: URL? = nil, from pane: PaneState? = nil) -> URL {
        if let explicitURL {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: explicitURL.path, isDirectory: &isDir), isDir.boolValue {
                return explicitURL
            }
        }
        let active = pane ?? focusedPane
        if let selected = active.primarySelectedItem, selected.isDirectory {
            return selected.url
        }
        return active.currentURL
    }

    func addSpace(at url: URL? = nil) {
        let active = focusedPane
        let targetURL = resolveNewSpaceURL(explicitURL: url, from: active)
        // True Hyprland Dwindle spiral: alternate split axis perpendicular to the parent split (H -> V -> H -> V...)
        let parentAxis = root.parentSplitAxis(for: active.id)
        let axis: SplitAxis
        if let parentAxis {
            axis = parentAxis == .horizontal ? .vertical : .horizontal
        } else {
            axis = .horizontal
        }

        let offset = CGFloat((paneCount % 6) * 28)
        let frame = CGRect(x: 36 + offset, y: 36 + offset, width: 520, height: 420)
        topZIndex += 1

        let newPane = PaneState(
            url: targetURL,
            showHidden: showHiddenFiles,
            sortBy: sortOrder,
            ascending: sortAscending,
            floatFrame: frame,
            zIndex: topZIndex
        )
        newPane.viewMode = defaultViewMode
        root = root.splitting(paneID: active.id, axis: axis, newPane: newPane)
        focusedPaneID = newPane.id
        zoomedPaneID = nil
    }

    func toggleSplitDirection() {
        guard paneCount > 1 else { return }
        root = root.togglingParentSplitAxis(for: focusedPaneID)
    }

    func cycleLayoutMode() {
        let modes = LayoutMode.allCases
        guard let idx = modes.firstIndex(of: layoutMode) else { return }
        layoutMode = modes[(idx + 1) % modes.count]
        zoomedPaneID = nil
        saveConfig()
    }

    func closePane(_ id: UUID) {
        if let dying = root.allPanes.first(where: { $0.id == id }) {
            dying.stopWatching()
        }
        guard paneCount > 1, let updated = root.removing(paneID: id) else { return }
        root = updated
        if zoomedPaneID == id { zoomedPaneID = nil }
        if focusedPaneID == id, let next = root.allPanes.first {
            focusedPaneID = next.id
        }
    }

    func cycleFocus(forward: Bool) {
        let panes = root.allPanes
        guard panes.count > 1, let idx = panes.firstIndex(where: { $0.id == focusedPaneID }) else { return }
        let nextIdx = forward
            ? (idx + 1) % panes.count
            : (idx - 1 + panes.count) % panes.count
        focusPane(panes[nextIdx].id)
    }

    func neighborPaneID(from sourceID: UUID, direction: NavigationDirection) -> UUID? {
        let panes = root.allPanes
        guard panes.count > 1 else { return nil }

        if layoutMode == .scroll {
            guard let idx = panes.firstIndex(where: { $0.id == sourceID }) else { return nil }
            switch direction {
            case .left:
                return idx > 0 ? panes[idx - 1].id : nil
            case .right:
                return idx < panes.count - 1 ? panes[idx + 1].id : nil
            case .up, .down:
                return nil
            }
        }

        let rects: [UUID: CGRect]
        if layoutMode == .float {
            rects = Dictionary(uniqueKeysWithValues: panes.map { ($0.id, $0.floatFrame) })
        } else {
            rects = root.layoutRects(in: CGRect(x: 0, y: 0, width: 1000, height: 1000))
        }

        guard let src = rects[sourceID] else { return nil }
        let eps: CGFloat = 0.5

        var bestID: UUID?
        var bestScore: (Int, CGFloat, CGFloat)? // (overlapPenalty 0/1, primaryGap, perpDistance)

        for (id, cand) in rects where id != sourceID {
            let primaryGap: CGFloat
            let overlapsPerp: Bool
            let perpDist: CGFloat

            switch direction {
            case .left:
                guard cand.midX < src.midX - eps else { continue }
                primaryGap = max(0, src.minX - cand.maxX) + (src.midX - cand.midX) * 0.01
                overlapsPerp = min(src.maxY, cand.maxY) > max(src.minY, cand.minY) + eps
                perpDist = abs(cand.midY - src.midY)
            case .right:
                guard cand.midX > src.midX + eps else { continue }
                primaryGap = max(0, cand.minX - src.maxX) + (cand.midX - src.midX) * 0.01
                overlapsPerp = min(src.maxY, cand.maxY) > max(src.minY, cand.minY) + eps
                perpDist = abs(cand.midY - src.midY)
            case .up:
                guard cand.midY < src.midY - eps else { continue }
                primaryGap = max(0, src.minY - cand.maxY) + (src.midY - cand.midY) * 0.01
                overlapsPerp = min(src.maxX, cand.maxX) > max(src.minX, cand.minX) + eps
                perpDist = abs(cand.midX - src.midX)
            case .down:
                guard cand.midY > src.midY + eps else { continue }
                primaryGap = max(0, cand.minY - src.maxY) + (cand.midY - src.midY) * 0.01
                overlapsPerp = min(src.maxX, cand.maxX) > max(src.minX, cand.minX) + eps
                perpDist = abs(cand.midX - src.midX)
            }

            let score = (overlapsPerp ? 0 : 1, primaryGap, perpDist)
            if let currentBest = bestScore {
                if score < currentBest {
                    bestScore = score
                    bestID = id
                }
            } else {
                bestScore = score
                bestID = id
            }
        }

        return bestID
    }

    func focusPane(direction: NavigationDirection) {
        guard let targetID = neighborPaneID(from: focusedPaneID, direction: direction) else { return }
        focusPane(targetID)
    }

    func swapFocusedPane(direction: NavigationDirection) {
        guard paneCount > 1,
              let targetID = neighborPaneID(from: focusedPaneID, direction: direction) else { return }

        if layoutMode == .float {
            let panes = root.allPanes
            if let a = panes.first(where: { $0.id == focusedPaneID }),
               let b = panes.first(where: { $0.id == targetID }) {
                let tmp = a.floatFrame
                a.floatFrame = b.floatFrame
                b.floatFrame = tmp
                focusPane(a.id)
            }
        } else {
            root = root.swapping(paneID: focusedPaneID, with: targetID)
            zoomedPaneID = nil
        }
    }

    func reloadAllPanes() {
        for pane in root.allPanes {
            pane.reload(showHidden: showHiddenFiles, sortBy: sortOrder, ascending: sortAscending)
        }
    }

    // MARK: - External / CLI Open

    func openExternalURLs(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let fm = FileManager.default
        for (idx, rawURL) in urls.enumerated() {
            let url = rawURL.standardizedFileURL
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if idx > 0 {
                addSpace()
            }
            if isDir.boolValue {
                navigateFocused(to: url)
            } else {
                let parent = url.deletingLastPathComponent()
                navigateFocused(to: parent)
                let pane = focusedPane
                pane.selectedIDs = [url]
                pane.lastSelectedURL = url
                pane.selectionAnchorURL = url
            }
        }
    }

    // MARK: - File Operations

    var canUndo: Bool { undoStack.canUndo }
    var canRedo: Bool { undoStack.canRedo }
    var undoMenuTitle: String {
        if let name = undoStack.undoActionName { return "Undo \(name)" }
        return "Undo"
    }
    var redoMenuTitle: String {
        if let name = undoStack.redoActionName { return "Redo \(name)" }
        return "Redo"
    }

    func resolveConflict(_ resolution: ConflictResolution, applyToAll: Bool) {
        pendingConflict = nil
        if let cont = conflictContinuation {
            conflictContinuation = nil
            cont.resume(returning: ConflictDecision(resolution, applyToAll: applyToAll))
        }
    }

    func cancelActiveOperation() {
        activeOperation?.isCancelling = true
        activeOperationTask?.cancel()
        if let cont = conflictContinuation {
            conflictContinuation = nil
            pendingConflict = nil
            cont.resume(returning: ConflictDecision(.cancel))
        }
    }

    @MainActor
    private func requestConflictDecision(source: URL, destination: URL, remaining: Int, isMove: Bool) async -> ConflictDecision {
        await withCheckedContinuation { continuation in
            self.conflictContinuation = continuation
            self.pendingConflict = FileConflictPrompt(
                sourceURL: source,
                destinationURL: destination,
                remainingCount: remaining,
                isMove: isMove
            )
        }
    }

    func createNewFolder(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        switch FileOps.createFolderResult(in: targetPane.currentURL) {
        case .success(let created):
            reloadAllPanes()
            targetPane.selectedIDs = [created]
            targetPane.lastSelectedURL = created
            targetPane.selectionAnchorURL = created
            beginRename(url: created, in: targetPane.id)
        case .failure(let error):
            showToast("Couldn't create folder: \(error.localizedDescription)", isError: true)
        }
    }

    func beginRename(url: URL, in paneID: UUID? = nil) {
        renamingURL = url
        renamingPaneID = paneID ?? focusedPaneID
        renameDraft = url.lastPathComponent
    }

    func commitRename() {
        guard let url = renamingURL else { return }
        let newName = renameDraft
        let targetPaneID = renamingPaneID ?? focusedPaneID
        renamingURL = nil
        renamingPaneID = nil
        switch FileOps.renameResult(url: url, to: newName) {
        case .success(let renamed):
            if renamed.standardizedFileURL != url.standardizedFileURL || renamed.lastPathComponent != url.lastPathComponent {
                undoStack.record(.rename(from: url, to: renamed))
            }
            reloadAllPanes()
            if let pane = root.allPanes.first(where: { $0.id == targetPaneID }) {
                pane.selectedIDs = [renamed]
                pane.lastSelectedURL = renamed
                pane.selectionAnchorURL = renamed
            }
        case .failure(let error):
            showToast("Rename failed: \(error.localizedDescription)", isError: true)
        }
    }

    func cancelRename() {
        renamingURL = nil
        renamingPaneID = nil
        renameDraft = ""
    }

    func copySelection(from pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = targetPane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        clipboardURLs = urls
        clipboardIsCut = false
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(urls as [NSURL])
        lastPasteboardChangeCount = pb.changeCount
        showToast("Copied \(urls.count) item\(urls.count == 1 ? "" : "s")")
    }

    func cutSelection(from pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = targetPane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        clipboardURLs = urls
        clipboardIsCut = true
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(urls as [NSURL])
        lastPasteboardChangeCount = pb.changeCount
        showToast("Cut \(urls.count) item\(urls.count == 1 ? "" : "s")")
    }

    var canPasteFiles: Bool {
        if !clipboardURLs.isEmpty { return true }
        let pb = NSPasteboard.general
        return pb.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
    }

    func paste(into pane: PaneState? = nil, forceMove: Bool = false) {
        let targetPane = pane ?? focusedPane
        let pb = NSPasteboard.general

        // If user copied files externally (e.g. Finder) since our last Diver copy/cut, prefer system pasteboard
        let urlsToPaste: [URL]
        let isCut: Bool
        let fromInternalClipboard: Bool
        if pb.changeCount != lastPasteboardChangeCount,
           let external = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !external.isEmpty {
            urlsToPaste = external
            isCut = forceMove
            fromInternalClipboard = false
        } else if !clipboardURLs.isEmpty {
            urlsToPaste = clipboardURLs
            isCut = forceMove || clipboardIsCut
            fromInternalClipboard = true
        } else {
            return
        }

        runTransfer(
            urls: urlsToPaste,
            to: targetPane.currentURL,
            copy: !isCut,
            clearClipboardOnMove: fromInternalClipboard && isCut
        )
    }

    func transferDropped(urls: [URL], to destinationDir: URL, copy: Bool) {
        guard !urls.isEmpty else { return }
        runTransfer(urls: urls, to: destinationDir, copy: copy, clearClipboardOnMove: false)
    }

    private func runTransfer(urls: [URL], to destinationDir: URL, copy: Bool, clearClipboardOnMove: Bool) {
        guard !urls.isEmpty else { return }
        if activeOperationTask != nil {
            showToast("Wait for the current file operation to finish", isError: true)
            return
        }

        let verb = copy ? "Copying" : "Moving"
        let title = "\(verb) \(urls.count) item\(urls.count == 1 ? "" : "s")…"

        activeOperationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeOperation = ActiveFileOperation(
                title: title,
                currentItemName: urls.first?.lastPathComponent ?? "",
                completedItems: 0,
                totalItems: urls.count
            )

            let result = await FileOps.transferAsync(
                urls: urls,
                to: destinationDir,
                copy: copy,
                onProgress: { [weak self] done, total, name in
                    self?.activeOperation?.completedItems = done
                    self?.activeOperation?.totalItems = total
                    self?.activeOperation?.currentItemName = name
                },
                onConflict: { [weak self] src, dst, remaining in
                    guard let self else { return ConflictDecision(.cancel) }
                    return await self.requestConflictDecision(
                        source: src,
                        destination: dst,
                        remaining: remaining,
                        isMove: !copy
                    )
                }
            )

            self.activeOperation = nil
            self.activeOperationTask = nil
            self.pendingConflict = nil

            if !copy && !result.pairs.isEmpty {
                self.undoStack.record(.move(pairs: result.pairs))
            }

            if clearClipboardOnMove {
                let succeededSet = Set(result.succeededSources)
                self.clipboardURLs.removeAll { succeededSet.contains($0) }
                if self.clipboardURLs.isEmpty {
                    self.clipboardIsCut = false
                }
            }

            self.reloadAllPanes()

            if let firstFailure = result.failures.first {
                self.showToast(firstFailure.1, isError: true)
            } else if result.wasCancelled {
                let doneCount = result.pairs.count
                if doneCount > 0 {
                    self.showToast("Cancelled (\(doneCount) completed)")
                } else {
                    self.showToast("Operation cancelled")
                }
            } else if !result.pairs.isEmpty {
                let past = copy ? "Copied" : "Moved"
                self.showToast("\(past) \(result.pairs.count) item\(result.pairs.count == 1 ? "" : "s")")
            }
        }
    }

    func duplicateSelection(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = targetPane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        if activeOperationTask != nil {
            showToast("Wait for the current file operation to finish", isError: true)
            return
        }

        activeOperationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeOperation = ActiveFileOperation(
                title: "Duplicating \(urls.count) item\(urls.count == 1 ? "" : "s")…",
                currentItemName: urls.first?.lastPathComponent ?? "",
                completedItems: 0,
                totalItems: urls.count
            )

            let result = await FileOps.duplicateAsync(
                urls: urls,
                onProgress: { [weak self] done, total, name in
                    self?.activeOperation?.completedItems = done
                    self?.activeOperation?.totalItems = total
                    self?.activeOperation?.currentItemName = name
                }
            )

            self.activeOperation = nil
            self.activeOperationTask = nil
            self.reloadAllPanes()

            if !result.pairs.isEmpty {
                let created = result.succeededDestinations
                targetPane.selectedIDs = Set(created)
                targetPane.lastSelectedURL = created.first
                targetPane.selectionAnchorURL = created.first
            }
            if let firstFailure = result.failures.first {
                self.showToast("Duplicate failed: \(firstFailure.1)", isError: true)
            } else if result.wasCancelled {
                self.showToast("Duplicate cancelled")
            }
        }
    }

    func trashSelection(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = targetPane.selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        if activeOperationTask != nil {
            showToast("Wait for the current file operation to finish", isError: true)
            return
        }

        activeOperationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeOperation = ActiveFileOperation(
                title: "Moving \(urls.count) item\(urls.count == 1 ? "" : "s") to Trash…",
                currentItemName: urls.first?.lastPathComponent ?? "",
                completedItems: 0,
                totalItems: urls.count
            )

            let result = await FileOps.trashAsync(
                urls: urls,
                onProgress: { [weak self] done, total, name in
                    self?.activeOperation?.completedItems = done
                    self?.activeOperation?.totalItems = total
                    self?.activeOperation?.currentItemName = name
                }
            )

            self.activeOperation = nil
            self.activeOperationTask = nil

            let trashedSet = Set(result.succeededSources)
            targetPane.selectedIDs.subtract(trashedSet)
            if let last = targetPane.lastSelectedURL, trashedSet.contains(last) {
                targetPane.lastSelectedURL = targetPane.selectedIDs.first
            }
            if let anchor = targetPane.selectionAnchorURL, trashedSet.contains(anchor) {
                targetPane.selectionAnchorURL = targetPane.lastSelectedURL
            }

            if !result.pairs.isEmpty {
                self.undoStack.record(.trash(pairs: result.pairs))
            }

            self.reloadAllPanes()
            if let firstFailure = result.failures.first {
                self.showToast("Couldn't trash item: \(firstFailure.1)", isError: true)
            } else if result.wasCancelled {
                self.showToast("Trash cancelled")
            } else if !result.pairs.isEmpty {
                self.showToast("Moved \(result.pairs.count) item\(result.pairs.count == 1 ? "" : "s") to Trash")
            }
        }
    }

    func undo() {
        guard activeOperationTask == nil, let action = undoStack.popUndo() else { return }
        activeOperationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeOperation = ActiveFileOperation(
                title: "Undoing \(action.displayName)…",
                currentItemName: "",
                completedItems: 0,
                totalItems: 1
            )
            let outcome = await FileOps.executeUndo(action)
            self.activeOperation = nil
            self.activeOperationTask = nil
            if let redoAction = outcome.redoOrUndoAction {
                self.undoStack.pushRedo(redoAction)
            }
            self.reloadAllPanes()
            if let firstError = outcome.failures.first {
                self.showToast(firstError, isError: true)
            } else {
                self.showToast(outcome.summary)
            }
        }
    }

    func redo() {
        guard activeOperationTask == nil, let action = undoStack.popRedo() else { return }
        activeOperationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeOperation = ActiveFileOperation(
                title: "Redoing \(action.displayName)…",
                currentItemName: "",
                completedItems: 0,
                totalItems: 1
            )
            let outcome = await FileOps.executeRedo(action)
            self.activeOperation = nil
            self.activeOperationTask = nil
            if let undoAction = outcome.redoOrUndoAction {
                self.undoStack.pushUndo(undoAction)
            }
            self.reloadAllPanes()
            if let firstError = outcome.failures.first {
                self.showToast(firstError, isError: true)
            } else {
                self.showToast(outcome.summary)
            }
        }
    }

    func pinFolder(_ url: URL) {
        let std = url.standardizedFileURL
        guard !pinnedFolders.contains(where: { $0.standardizedFileURL == std }) else { return }
        pinnedFolders.append(std)
        saveConfig()
    }

    func unpinFolder(_ url: URL) {
        let std = url.standardizedFileURL
        pinnedFolders.removeAll { $0.standardizedFileURL == std }
        saveConfig()
    }
}
