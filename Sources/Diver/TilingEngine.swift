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

enum ViewMode: String, CaseIterable {
    case grid
    case list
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
        if modifiers.contains(.command) {
            if selectedIDs.contains(item.url) {
                selectedIDs.remove(item.url)
                if lastSelectedURL == item.url {
                    lastSelectedURL = selectedIDs.first
                }
            } else {
                selectedIDs.insert(item.url)
                lastSelectedURL = item.url
            }
        } else if modifiers.contains(.shift),
                  let anchor = lastSelectedURL,
                  let startIdx = filteredItems.firstIndex(where: { $0.url == anchor }),
                  let endIdx = filteredItems.firstIndex(where: { $0.url == item.url }) {
            let range = min(startIdx, endIdx)...max(startIdx, endIdx)
            selectedIDs = Set(filteredItems[range].map(\.url))
        } else {
            selectedIDs = [item.url]
            lastSelectedURL = item.url
        }
    }

    func selectAll() {
        selectedIDs = Set(filteredItems.map(\.url))
        lastSelectedURL = filteredItems.first?.url
    }

    func moveSelection(delta: Int) {
        let list = filteredItems
        guard !list.isEmpty else { return }
        if let current = primarySelectedItem,
           let idx = list.firstIndex(where: { $0.url == current.url }) {
            let nextIdx = min(max(idx + delta, 0), list.count - 1)
            let next = list[nextIdx]
            selectedIDs = [next.url]
            lastSelectedURL = next.url
        } else {
            let first = delta >= 0 ? list[0] : list[list.count - 1]
            selectedIDs = [first.url]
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
        reload(showHidden: showHidden, sortBy: sortBy, ascending: ascending)
    }

    func goForward(showHidden: Bool, sortBy: SortOrder = .name, ascending: Bool = true) {
        guard canGoForward else { return }
        historyIndex += 1
        currentURL = history[historyIndex]
        selectedIDs.removeAll()
        lastSelectedURL = nil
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
                }
            }
        }
    }

    func stopWatching() {
        watcher.stop()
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
    var terminalApp: String
    var pinnedFolders: [URL]

    var isEditingPath: Bool = false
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

    @ObservationIgnored private var lastPasteboardChangeCount: Int = -1
    @ObservationIgnored private var pendingConfigSave: DispatchWorkItem?
    @ObservationIgnored private var pendingToastDismiss: DispatchWorkItem?
    @ObservationIgnored private var volumeObservers: [NSObjectProtocol] = []

    init() {
        let cfg = DiverConfig.load()
        let loadedTheme = DiverTheme.find(id: cfg.themeID) ?? .eldritch
        let loadedIconStyle = DiverConfig.iconStyle(from: cfg.iconStyleKey)
        let loadedAppIcon = AppIconVariant(rawValue: cfg.appIconKey) ?? .swanOcean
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
        // Matches FilePaneView grid: .padding(14), spacing: 12, minimum: iconSize + 44
        let available = max(1, size.width - 28)
        let minItemWidth = iconSize + 44
        let spacing: CGFloat = 12
        let cols = Int(floor((available + spacing) / (minItemWidth + spacing)))
        return max(1, cols)
    }

    func reloadConfig(notify: Bool = false) {
        let cfg = DiverConfig.load()
        theme = DiverTheme.find(id: cfg.themeID) ?? .eldritch
        appIcon = AppIconVariant(rawValue: cfg.appIconKey) ?? .swanOcean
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
        let pane = focusedPane
        pane.scrollWidth = min(max(pane.scrollWidth + delta, 280), 960)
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

    func addSpace() {
        let active = focusedPane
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
            url: active.currentURL,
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

    func reloadAllPanes() {
        for pane in root.allPanes {
            pane.reload(showHidden: showHiddenFiles, sortBy: sortOrder, ascending: sortAscending)
        }
    }

    // MARK: - File Operations

    func createNewFolder(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        switch FileOps.createFolderResult(in: targetPane.currentURL) {
        case .success(let created):
            reloadAllPanes()
            targetPane.selectedIDs = [created]
            targetPane.lastSelectedURL = created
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
            reloadAllPanes()
            if let pane = root.allPanes.first(where: { $0.id == targetPaneID }) {
                pane.selectedIDs = [renamed]
                pane.lastSelectedURL = renamed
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
        let urls = Array(targetPane.selectedIDs)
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
        let urls = Array(targetPane.selectedIDs)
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

    func paste(into pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let pb = NSPasteboard.general

        // If user copied files externally (e.g. Finder) since our last Diver copy/cut, prefer system pasteboard
        let urlsToPaste: [URL]
        let isCut: Bool
        if pb.changeCount != lastPasteboardChangeCount,
           let external = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !external.isEmpty {
            urlsToPaste = external
            isCut = false
        } else if !clipboardURLs.isEmpty {
            urlsToPaste = clipboardURLs
            isCut = clipboardIsCut
        } else {
            return
        }

        let result = FileOps.transferResult(urls: urlsToPaste, to: targetPane.currentURL, copy: !isCut)
        if isCut {
            let succeededSet = Set(result.succeeded)
            clipboardURLs.removeAll { succeededSet.contains($0) }
            if clipboardURLs.isEmpty {
                clipboardIsCut = false
            }
        }
        reloadAllPanes()

        if let firstFailure = result.failures.first {
            showToast(firstFailure.1, isError: true)
        } else if !result.succeeded.isEmpty {
            let verb = isCut ? "Moved" : "Pasted"
            showToast("\(verb) \(result.succeeded.count) item\(result.succeeded.count == 1 ? "" : "s")")
        }
    }

    func transferDropped(urls: [URL], to destinationDir: URL, copy: Bool) {
        let result = FileOps.transferResult(urls: urls, to: destinationDir, copy: copy)
        reloadAllPanes()
        if let firstFailure = result.failures.first {
            showToast(firstFailure.1, isError: true)
        }
    }

    func duplicateSelection(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = Array(targetPane.selectedIDs)
        guard !urls.isEmpty else { return }
        let result = FileOps.duplicateResult(urls: urls)
        reloadAllPanes()
        if !result.succeeded.isEmpty {
            targetPane.selectedIDs = Set(result.succeeded)
            targetPane.lastSelectedURL = result.succeeded.first
        }
        if let firstFailure = result.failures.first {
            showToast("Duplicate failed: \(firstFailure.1)", isError: true)
        }
    }

    func trashSelection(in pane: PaneState? = nil) {
        let targetPane = pane ?? focusedPane
        let urls = Array(targetPane.selectedIDs)
        guard !urls.isEmpty else { return }
        let result = FileOps.trashResult(urls: urls)
        let trashedSet = Set(result.succeeded)
        targetPane.selectedIDs.subtract(trashedSet)
        if let last = targetPane.lastSelectedURL, trashedSet.contains(last) {
            targetPane.lastSelectedURL = targetPane.selectedIDs.first
        }
        reloadAllPanes()
        if let firstFailure = result.failures.first {
            showToast("Couldn't trash item: \(firstFailure.1)", isError: true)
        } else if !result.succeeded.isEmpty {
            showToast("Moved \(result.succeeded.count) item\(result.succeeded.count == 1 ? "" : "s") to Trash")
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
