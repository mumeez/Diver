import SwiftUI
import AppKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onOpenURLs: (([URL]) -> Void)? {
        didSet {
            guard let handler = onOpenURLs, !pendingOpenURLs.isEmpty else { return }
            let queued = pendingOpenURLs
            pendingOpenURLs.removeAll()
            DispatchQueue.main.async {
                handler(queued)
            }
        }
    }
    private var pendingOpenURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let cfg = DiverConfig.load()
        let icon = AppIconVariant.find(id: cfg.appIconKey) ?? .maskDark
        icon.applyToDock()

        let cliURLs = Self.resolveCLIArguments(Array(CommandLine.arguments.dropFirst()))
        if !cliURLs.isEmpty {
            deliverOpenURLs(cliURLs)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        deliverOpenURLs(urls)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func deliverOpenURLs(_ urls: [URL]) {
        let valid = urls.filter { $0.isFileURL }
        guard !valid.isEmpty else { return }
        if let handler = onOpenURLs {
            DispatchQueue.main.async {
                handler(valid)
            }
        } else {
            pendingOpenURLs.append(contentsOf: valid)
        }
    }

    static func resolveCLIArguments(_ args: [String], currentDirectory: String = FileManager.default.currentDirectoryPath) -> [URL] {
        var resolved: [URL] = []
        var skipNext = false
        for arg in args {
            if skipNext {
                skipNext = false
                continue
            }
            if arg == "-NSDocumentRevisionsDebugMode" || arg == "-ApplePersistenceIgnoreState" {
                skipNext = true
                continue
            }
            if arg.hasPrefix("-") { continue }
            let expanded = (arg as NSString).expandingTildeInPath
            let url: URL
            if expanded.hasPrefix("/") {
                url = URL(fileURLWithPath: expanded).standardizedFileURL
            } else {
                url = URL(fileURLWithPath: currentDirectory).appendingPathComponent(expanded).standardizedFileURL
            }
            if FileManager.default.fileExists(atPath: url.path) {
                resolved.append(url)
            }
        }
        return resolved
    }
}

private func isTextInputFocused() -> Bool {
    guard let firstResponder = NSApp.keyWindow?.firstResponder else { return false }
    return firstResponder is NSTextView || firstResponder is NSTextField
}

struct WindowTranslucencyBridge: NSViewRepresentable {
    let opacity: Double

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .hudWindow
        view.state = .active
        DispatchQueue.main.async { apply(to: view.window, effectView: view) }
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        DispatchQueue.main.async { apply(to: nsView.window, effectView: nsView) }
    }

    private func apply(to window: NSWindow?, effectView: NSVisualEffectView) {
        let clamped = min(max(opacity, 0.78), 1.0)
        let isTranslucent = clamped < 0.999
        effectView.isHidden = !isTranslucent
        guard let window else { return }
        window.alphaValue = 1.0
        window.isOpaque = !isTranslucent
        window.backgroundColor = isTranslucent ? .clear : .windowBackgroundColor
    }
}

@main
struct DiverApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var store = DiverStore()

    var body: some Scene {
        WindowGroup {
            MainWindowView(store: store, appDelegate: appDelegate)
                .frame(minWidth: 960, minHeight: 600)
                .preferredColorScheme(store.theme.isLight ? .light : .dark)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandMenu("Diver") {
                Button("Command Palette & Jump...") {
                    store.showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("Settings...") {
                    store.showSettings.toggle()
                }
                .keyboardShortcut(",", modifiers: .command)

                Button("Reload Config") {
                    withAnimation(.easeInOut(duration: 0.15)) { store.reloadConfig(notify: true) }
                }
                .keyboardShortcut(",", modifiers: [.command, .shift])

                Divider()

                Button("Add Space") {
                    withAnimation(.spring(duration: 0.22)) { store.addSpace() }
                }
                .keyboardShortcut("\\", modifiers: .command)

                Button("Cycle Window Mode (Dwindle / Scroll / Float)") {
                    withAnimation(.spring(duration: 0.22)) { store.cycleLayoutMode() }
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button("Toggle Split Direction") {
                    withAnimation(.spring(duration: 0.22)) { store.toggleSplitDirection() }
                }
                .keyboardShortcut("j", modifiers: .command)
                .disabled(store.paneCount <= 1 || store.layoutMode != .tile)

                Button(store.zoomedPaneID == nil ? "Zoom Active Space" : "Unzoom Active Space") {
                    withAnimation(.spring(duration: 0.22)) { store.toggleZoomActivePane() }
                }
                .keyboardShortcut(.return, modifiers: [.command, .shift])
                .disabled(store.paneCount <= 1)

                Button("Widen Scroll Column") {
                    withAnimation(.easeOut(duration: 0.15)) { store.adjustFocusedScrollWidth(delta: 100) }
                }
                .keyboardShortcut("=", modifiers: .command)
                .disabled(store.layoutMode != .scroll)

                Button("Narrow Scroll Column") {
                    withAnimation(.easeOut(duration: 0.15)) { store.adjustFocusedScrollWidth(delta: -100) }
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(store.layoutMode != .scroll)

                Button(store.paneCount > 1 ? "Close Active Space" : "Close Window") {
                    if store.paneCount > 1 {
                        store.closePane(store.focusedPaneID)
                    } else {
                        NSApp.keyWindow?.performClose(nil)
                    }
                }
                .keyboardShortcut("w", modifiers: .command)

                Divider()

                Button("Next Space") { store.cycleFocus(forward: true) }
                    .keyboardShortcut("]", modifiers: [.command, .shift])

                Button("Previous Space") { store.cycleFocus(forward: false) }
                    .keyboardShortcut("[", modifiers: [.command, .shift])

                Divider()

                Button("Back") {
                    store.focusedPane.goBack(
                        showHidden: store.showHiddenFiles,
                        sortBy: store.sortOrder,
                        ascending: store.sortAscending
                    )
                }
                .keyboardShortcut("[", modifiers: .command)

                Button("Forward") {
                    store.focusedPane.goForward(
                        showHidden: store.showHiddenFiles,
                        sortBy: store.sortOrder,
                        ascending: store.sortAscending
                    )
                }
                .keyboardShortcut("]", modifiers: .command)

                Button("Enclosing Folder") {
                    store.focusedPane.goToParent(
                        showHidden: store.showHiddenFiles,
                        sortBy: store.sortOrder,
                        ascending: store.sortAscending
                    )
                }
                .keyboardShortcut(.upArrow, modifiers: .command)

                Button("Edit Path") { store.isEditingPath = true }
                    .keyboardShortcut("l", modifiers: .command)

                Button("Filter Current Space") { store.focusFilterTrigger += 1 }
                    .keyboardShortcut("f", modifiers: .command)

                Divider()

                Button("Toggle Sidebar") {
                    withAnimation(.easeOut(duration: 0.15)) {
                        store.showSidebar.toggle()
                        store.saveConfig()
                    }
                }
                .keyboardShortcut("b", modifiers: .command)

                Button("Toggle Preview Pane") {
                    withAnimation(.easeOut(duration: 0.15)) {
                        store.showPreview.toggle()
                        store.saveConfig()
                    }
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button(store.showHiddenFiles ? "Hide Hidden Files" : "Show Hidden Files") {
                    store.showHiddenFiles.toggle()
                    store.reloadAllPanes()
                    store.saveConfig()
                }
                .keyboardShortcut(".", modifiers: [.command, .shift])
            }

            CommandMenu("Spaces") {
                Button("Focus Pane Left") {
                    withAnimation(.easeOut(duration: 0.14)) { store.focusPane(direction: .left) }
                }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                .disabled(store.paneCount <= 1)

                Button("Focus Pane Right") {
                    withAnimation(.easeOut(duration: 0.14)) { store.focusPane(direction: .right) }
                }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                .disabled(store.paneCount <= 1)

                Button("Focus Pane Up") {
                    withAnimation(.easeOut(duration: 0.14)) { store.focusPane(direction: .up) }
                }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(store.paneCount <= 1)

                Button("Focus Pane Down") {
                    withAnimation(.easeOut(duration: 0.14)) { store.focusPane(direction: .down) }
                }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(store.paneCount <= 1)

                Divider()

                Button("Move / Swap Pane Left") {
                    withAnimation(.spring(duration: 0.22)) { store.swapFocusedPane(direction: .left) }
                }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option, .shift])
                .disabled(store.paneCount <= 1)

                Button("Move / Swap Pane Right") {
                    withAnimation(.spring(duration: 0.22)) { store.swapFocusedPane(direction: .right) }
                }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option, .shift])
                .disabled(store.paneCount <= 1)

                Button("Move / Swap Pane Up") {
                    withAnimation(.spring(duration: 0.22)) { store.swapFocusedPane(direction: .up) }
                }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option, .shift])
                .disabled(store.paneCount <= 1)

                Button("Move / Swap Pane Down") {
                    withAnimation(.spring(duration: 0.22)) { store.swapFocusedPane(direction: .down) }
                }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option, .shift])
                .disabled(store.paneCount <= 1)
            }

            CommandMenu("File Ops") {
                Button(store.undoMenuTitle) {
                    if isTextInputFocused() {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else {
                        store.undo()
                    }
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!isTextInputFocused() && !store.canUndo)

                Button(store.redoMenuTitle) {
                    if isTextInputFocused() {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else {
                        store.redo()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!isTextInputFocused() && !store.canRedo)

                Divider()

                Button("New Folder") { store.createNewFolder() }
                    .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("Open Selected") {
                    if let item = store.focusedPane.primarySelectedItem {
                        if item.isDirectory {
                            store.navigateFocused(to: item.url)
                        } else {
                            NSWorkspace.shared.open(item.url)
                        }
                    }
                }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(store.focusedPane.primarySelectedItem == nil)

                Button("Rename") {
                    if let item = store.focusedPane.primarySelectedItem {
                        store.beginRename(url: item.url)
                    }
                }
                .disabled(store.focusedPane.primarySelectedItem == nil)

                Button("Duplicate") { store.duplicateSelection() }
                    .keyboardShortcut("d", modifiers: .command)
                    .disabled(store.focusedPane.selectedIDs.isEmpty)

                Divider()

                Button("Copy") {
                    if isTextInputFocused() {
                        NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
                    } else {
                        store.copySelection()
                    }
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Cut") {
                    if isTextInputFocused() {
                        NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
                    } else {
                        store.cutSelection()
                    }
                }
                .keyboardShortcut("x", modifiers: .command)

                Button("Paste") {
                    if isTextInputFocused() {
                        NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
                    } else {
                        store.paste()
                    }
                }
                .keyboardShortcut("v", modifiers: .command)

                Button("Move Items Here") {
                    if !isTextInputFocused() {
                        store.paste(forceMove: true)
                    }
                }
                .keyboardShortcut("v", modifiers: [.command, .option])
                .disabled(!store.canPasteFiles)

                Button("Select All") {
                    if isTextInputFocused() {
                        NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                    } else {
                        store.focusedPane.selectAll()
                    }
                }
                .keyboardShortcut("a", modifiers: .command)

                Divider()

                Button("Move to Trash") { store.trashSelection() }
                    .keyboardShortcut(.delete, modifiers: .command)
                    .disabled(store.focusedPane.selectedIDs.isEmpty)

                Button("Open in \(store.terminalApp)") {
                    let target = store.focusedPane.primarySelectedItem?.url ?? store.focusedPane.currentURL
                    FileOps.openInTerminal(url: target, preferredApp: store.terminalApp)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
            }
        }
    }
}

struct MainWindowView: View {
    @Bindable var store: DiverStore
    let appDelegate: AppDelegate
    @State private var keyMonitor: Any?

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                TopToolbarView(store: store)

                Rectangle()
                    .fill(store.theme.border)
                    .frame(height: 1)

                HStack(spacing: 0) {
                    if store.showSidebar {
                        SidebarView(store: store)
                            .frame(width: 210)
                        Rectangle()
                            .fill(store.theme.border)
                            .frame(width: 1)
                    }

                    WorkspaceView(store: store)
                        .background(store.theme.background.opacity(store.windowOpacity))

                    if store.showPreview {
                        Rectangle()
                            .fill(store.theme.border)
                            .frame(width: 1)
                        PreviewInspectorView(store: store)
                            .frame(width: 270)
                    }
                }

                Rectangle()
                    .fill(store.theme.border)
                    .frame(height: 1)

                WindowStatusBarView(store: store)
            }
            .background(store.theme.background.opacity(store.windowOpacity))
            .foregroundStyle(store.theme.textPrimary)

            if store.showCommandPalette {
                CommandPaletteView(store: store)
                    .transition(.opacity)
            }

            if store.showSettings {
                SettingsView(store: store)
                    .transition(.opacity)
            }

            if let op = store.activeOperation {
                FileOperationHUDView(operation: op, theme: store.theme) {
                    store.cancelActiveOperation()
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let conflict = store.pendingConflict {
                FileConflictDialogView(conflict: conflict, theme: store.theme) { resolution, applyToAll in
                    store.resolveConflict(resolution, applyToAll: applyToAll)
                }
                .transition(.opacity)
            }

            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: store.toastIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.toastIsError ? Color.red : store.theme.accent)
                        Text(toast)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(store.theme.textPrimary)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(store.theme.surface)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(
                            store.toastIsError ? Color.red.opacity(0.6) : store.theme.accent.opacity(0.5),
                            lineWidth: 1
                        )
                    )
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
                    .padding(.bottom, 18)
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: store.toastMessage)
        .animation(.easeOut(duration: 0.18), value: store.activeOperation != nil)
        .animation(.easeOut(duration: 0.15), value: store.pendingConflict != nil)
        .background(WindowTranslucencyBridge(opacity: store.windowOpacity))
        .onAppear {
            appDelegate.onOpenURLs = { urls in
                store.openExternalURLs(urls)
            }
            installKeyMonitor()
        }
        .onDisappear { removeKeyMonitor() }
    }

    private func openSelectedItem() {
        if let item = store.focusedPane.primarySelectedItem {
            if item.isDirectory {
                store.navigateFocused(to: item.url)
            } else {
                NSWorkspace.shared.open(item.url)
            }
        }
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Let conflict dialog handle Escape
            if store.pendingConflict != nil {
                if event.keyCode == 53 {
                    store.resolveConflict(.cancel, applyToAll: false)
                    return nil
                }
                return event
            }
            // Let text inputs, command palette, settings, and rename fields handle keys normally
            if store.showCommandPalette || store.showSettings || store.isEditingPath || store.renamingURL != nil {
                return event
            }
            if let firstResponder = NSApp.keyWindow?.firstResponder,
               firstResponder is NSTextView || firstResponder is NSTextField {
                return event
            }

            let rawMods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            // Ignore .function / .numericPad flags that macOS attaches to arrow & F-keys
            let mods = rawMods.subtracting([.function, .numericPad])

            // Cmd+Down -> Open selected (Finder-style)
            if mods == .command && event.keyCode == 125 {
                if store.focusedPane.primarySelectedItem != nil {
                    openSelectedItem()
                    return nil
                }
            }

            // Arrow keys (with optional Shift to extend selection)
            if mods.isEmpty || mods == .shift {
                let extending = mods.contains(.shift)
                switch event.keyCode {
                case 126: // Up arrow
                    let cols = store.gridColumnCount(for: store.focusedPane)
                    store.focusedPane.moveSelection(delta: -cols, extending: extending)
                    return nil
                case 125: // Down arrow
                    let cols = store.gridColumnCount(for: store.focusedPane)
                    store.focusedPane.moveSelection(delta: cols, extending: extending)
                    return nil
                case 123: // Left arrow
                    store.focusedPane.moveSelection(delta: -1, extending: extending)
                    return nil
                case 124: // Right arrow
                    store.focusedPane.moveSelection(delta: 1, extending: extending)
                    return nil
                default:
                    break
                }
            }

            guard mods.isEmpty else { return event }

            switch event.keyCode {
            case 49: // Space -> QuickLook
                let urls = store.focusedPane.selectedItems.map(\.url)
                if !urls.isEmpty {
                    QuickLookCoordinator.shared.toggle(urls: urls)
                    return nil
                }
            case 120: // F2 -> Rename selected
                if let item = store.focusedPane.primarySelectedItem {
                    store.beginRename(url: item.url)
                    return nil
                }
            case 36: // Return -> Open selected or Rename (if Finder-style returnKeyRenames enabled)
                if let item = store.focusedPane.primarySelectedItem {
                    if store.returnKeyRenames {
                        store.beginRename(url: item.url)
                    } else {
                        openSelectedItem()
                    }
                    return nil
                }
            case 51: // Backspace -> Go up
                store.focusedPane.goToParent(
                    showHidden: store.showHiddenFiles,
                    sortBy: store.sortOrder,
                    ascending: store.sortAscending
                )
                return nil
            case 53: // Escape -> Clear selection
                if !store.focusedPane.selectedIDs.isEmpty {
                    store.focusedPane.clearSelection()
                    return nil
                }
            default:
                break
            }
            return event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
}

struct TopToolbarView: View {
    @Bindable var store: DiverStore
    @State private var pathInput: String = ""
    @FocusState private var isPathFocused: Bool
    @FocusState private var isFilterFocused: Bool

    var body: some View {
        let pane = store.focusedPane
        HStack(spacing: 8) {
            Spacer().frame(width: 68)

            // 1. Sidebar toggle
            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    store.showSidebar.toggle()
                    store.saveConfig()
                }
            } label: {
                Image(systemName: "sidebar.left")
            }
            .help("Toggle Sidebar (⌘B)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme, isActive: store.showSidebar))

            // 2. Back / Forward
            HStack(spacing: 2) {
                Button {
                    pane.goBack(showHidden: store.showHiddenFiles, sortBy: store.sortOrder, ascending: store.sortAscending)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!pane.canGoBack)
                .help("Back (⌘[)")
                .buttonStyle(DiverIconButtonStyle(theme: store.theme))

                Button {
                    pane.goForward(showHidden: store.showHiddenFiles, sortBy: store.sortOrder, ascending: store.sortAscending)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!pane.canGoForward)
                .help("Forward (⌘])")
                .buttonStyle(DiverIconButtonStyle(theme: store.theme))
            }

            // 3. Breadcrumb / Path editor
            if store.isEditingPath {
                TextField("Path...", text: $pathInput)
                    .textFieldStyle(.plain)
                    .font(.system(.callout, design: .monospaced))
                    .focused($isPathFocused)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(store.theme.background)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.accent, lineWidth: 1))
                    .onAppear {
                        pathInput = pane.currentURL.path
                        isPathFocused = true
                    }
                    .onSubmit {
                        let expanded = (pathInput as NSString).expandingTildeInPath
                        let targetURL = URL(fileURLWithPath: expanded)
                        var isDir: ObjCBool = false
                        if FileManager.default.fileExists(atPath: targetURL.path, isDirectory: &isDir), isDir.boolValue {
                            store.navigate(pane, to: targetURL)
                        } else {
                            store.showToast("Folder not found: \(pathInput)", isError: true)
                        }
                        store.isEditingPath = false
                    }
                    .onExitCommand { store.isEditingPath = false }
            } else {
                BreadcrumbBar(url: pane.currentURL, theme: store.theme) { target in
                    store.navigate(pane, to: target)
                } onEditRequest: {
                    store.isEditingPath = true
                } onDropURLs: { urls, destination in
                    let copy = NSEvent.modifierFlags.contains(.option)
                    store.transferDropped(urls: urls, to: destination, copy: copy)
                }
                .layoutPriority(-1)
            }

            Spacer(minLength: 6)

            // 4. Filter (with ⌘K hint)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(store.theme.textSecondary)
                TextField("Filter · ⌘K", text: Bindable(pane).searchQuery)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .focused($isFilterFocused)
                    .frame(width: 112)
                    .onExitCommand {
                        pane.searchQuery = ""
                        isFilterFocused = false
                    }
                if !pane.searchQuery.isEmpty {
                    Button {
                        pane.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(store.theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(store.theme.background.opacity(0.8))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(isFilterFocused ? store.theme.accent : store.theme.border, lineWidth: 1))
            .onChange(of: store.focusFilterTrigger) { _, _ in
                isFilterFocused = true
            }

            // 5. Grid | List segmented toggle
            HStack(spacing: 2) {
                Button {
                    pane.viewMode = .grid
                } label: {
                    Image(systemName: "square.grid.2x2")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(pane.viewMode == .grid ? store.theme.accent : store.theme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(pane.viewMode == .grid ? store.theme.selection : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("Grid View")

                Button {
                    pane.viewMode = .list
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(pane.viewMode == .list ? store.theme.accent : store.theme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(pane.viewMode == .list ? store.theme.selection : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("List View")
            }
            .padding(2)
            .background(store.theme.background.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))

            // 6. Merged View Options menu (Hidden files, Sort, Icon style/size, Thumbnails)
            Menu {
                Button {
                    store.showHiddenFiles.toggle()
                    store.reloadAllPanes()
                    store.saveConfig()
                } label: {
                    HStack {
                        Text("Show Hidden Files")
                        if store.showHiddenFiles { Image(systemName: "checkmark") }
                    }
                }

                Button {
                    store.showThumbnails.toggle()
                    store.saveConfig()
                } label: {
                    HStack {
                        Text("Image & Video Thumbnails")
                        if store.showThumbnails { Image(systemName: "checkmark") }
                    }
                }

                Divider()

                Menu("Sort By (\(store.sortOrder.rawValue))") {
                    ForEach(SortOrder.allCases) { order in
                        Button {
                            if store.sortOrder == order {
                                store.sortAscending.toggle()
                            } else {
                                store.sortOrder = order
                            }
                            store.reloadAllPanes()
                            store.saveConfig()
                        } label: {
                            HStack {
                                Text(order.rawValue)
                                if store.sortOrder == order {
                                    Image(systemName: store.sortAscending ? "chevron.up" : "chevron.down")
                                }
                            }
                        }
                    }
                }

                Menu("Icon Style") {
                    ForEach(IconStyle.allCases) { style in
                        Button {
                            store.iconStyle = style
                            store.saveConfig()
                        } label: {
                            HStack {
                                Text(style.rawValue)
                                if store.iconStyle == style { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }

                Menu("Icon Size") {
                    ForEach([("Small (36 px)", CGFloat(36)), ("Compact (48 px)", CGFloat(48)), ("Medium (60 px)", CGFloat(60)), ("Large (76 px)", CGFloat(76))], id: \.0) { label, size in
                        Button {
                            store.iconSize = size
                            store.saveConfig()
                        } label: {
                            HStack {
                                Text(label)
                                if abs(store.iconSize - size) < 4 { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.callout)
                    .foregroundStyle(store.theme.textPrimary)
                    .padding(6)
                    .background(store.theme.background.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("View Options (Sort, Hidden Files, Icons)")

            // 7. Visible 3-segment Layout Mode control (Dwindle | Scroll | Float)
            HStack(spacing: 2) {
                ForEach(LayoutMode.allCases) { mode in
                    let isActive = store.layoutMode == mode
                    Button {
                        withAnimation(.spring(duration: 0.22)) { store.setLayoutMode(mode) }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 10, weight: .semibold))
                            Text(mode.rawValue)
                                .font(.caption2.weight(isActive ? .semibold : .regular))
                        }
                        .foregroundStyle(isActive ? store.theme.accent : store.theme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(isActive ? store.theme.selection : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help("\(mode.rawValue) Layout (⌘⇧M)")
                }
            }
            .padding(2)
            .background(store.theme.background.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))

            // 8. Calm neutral Add Space (+) button
            Button {
                withAnimation(.spring(duration: 0.22)) { store.addSpace() }
            } label: {
                Image(systemName: "plus")
            }
            .help("Add Space (⌘\\) — opens selected folder or current directory")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme))

            // 9. Preview Inspector toggle
            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    store.showPreview.toggle()
                    store.saveConfig()
                }
            } label: {
                Image(systemName: "sidebar.right")
            }
            .help("Toggle Preview Pane (⌘⇧P)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme, isActive: store.showPreview))

            // 10. Settings button
            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    store.showSettings.toggle()
                }
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Settings (⌘,)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme, isActive: store.showSettings))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(store.theme.surface.opacity(store.windowOpacity))
    }
}

struct WindowStatusBarView: View {
    @Bindable var store: DiverStore

    private var summary: String {
        let pane = store.focusedPane
        let selected = pane.selectedItems
        if selected.isEmpty {
            return "\(pane.filteredItems.count) item\(pane.filteredItems.count == 1 ? "" : "s")"
        }
        let totalBytes = selected.filter { !$0.isDirectory }.reduce(Int64(0)) { $0 + $1.size }
        if totalBytes > 0 {
            let formatted = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            return "\(selected.count) of \(pane.filteredItems.count) selected · \(formatted)"
        }
        return "\(selected.count) of \(pane.filteredItems.count) selected"
    }

    var body: some View {
        let pane = store.focusedPane
        HStack(spacing: 10) {
            Text(pane.currentURL.path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(store.theme.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Text("·")
                .font(.caption2)
                .foregroundStyle(store.theme.textSecondary.opacity(0.6))

            Text(summary)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(store.theme.textPrimary.opacity(0.85))

            Spacer()

            if !store.clipboardURLs.isEmpty {
                Text("\(store.clipboardIsCut ? "Cut" : "Copied"): \(store.clipboardURLs.count)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(store.theme.accent)
            } else if store.paneCount > 1 {
                Text("\(store.paneCount) spaces · \(store.layoutMode.rawValue)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary.opacity(0.8))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(store.theme.surface.opacity(store.windowOpacity))
    }
}

struct BreadcrumbBar: View {
    let url: URL
    let theme: DiverTheme
    let onSelect: (URL) -> Void
    let onEditRequest: () -> Void
    let onDropURLs: ([URL], URL) -> Void
    @State private var targetedURL: URL?

    private var segments: [(name: String, url: URL)] {
        var result: [(String, URL)] = []
        var current = url.standardizedFileURL
        while current.path != "/" {
            result.append((current.lastPathComponent, current))
            current = current.deletingLastPathComponent()
        }
        result.append(("/", URL(fileURLWithPath: "/")))
        return result.reversed()
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(Array(segments.enumerated()), id: \.offset) { idx, seg in
                    if idx > 0 {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(theme.textSecondary.opacity(0.6))
                    }
                    let isTargeted = targetedURL == seg.url
                    Button(seg.name) { onSelect(seg.url) }
                        .buttonStyle(.plain)
                        .font(.system(.callout, design: .rounded).weight(idx == segments.count - 1 ? .semibold : .regular))
                        .foregroundStyle(idx == segments.count - 1 ? theme.textPrimary : theme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            isTargeted
                                ? theme.folderAccent.opacity(0.28)
                                : (idx == segments.count - 1 ? theme.selection : .clear)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .dropDestination(for: DraggedFileBatch.self) { batches, _ in
                            let urls = DraggedFileBatch.deduplicated(batches)
                            guard !urls.isEmpty else { return false }
                            onDropURLs(urls, seg.url)
                            return true
                        } isTargeted: { targeted in
                            if targeted {
                                targetedURL = seg.url
                            } else if targetedURL == seg.url {
                                targetedURL = nil
                            }
                        }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
        }
        .frame(minWidth: 120, maxWidth: 340)
        .background(theme.background.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .onTapGesture(count: 2) { onEditRequest() }
    }
}

struct SidebarView: View {
    @Bindable var store: DiverStore

    private var favorites: [(String, String, URL)] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            ("Home", "house", home),
            ("Desktop", "menubar.dock.rectangle", home.appendingPathComponent("Desktop")),
            ("Documents", "doc.on.doc", home.appendingPathComponent("Documents")),
            ("Downloads", "arrow.down.circle", home.appendingPathComponent("Downloads")),
            ("Applications", "square.grid.3x3", URL(fileURLWithPath: "/Applications"))
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                sectionHeader("PLACES")
                ForEach(favorites, id: \.2) { name, icon, url in
                    sidebarRow(name: name, icon: icon, url: url, isPinned: false)
                }

                if !store.pinnedFolders.isEmpty {
                    sectionHeader("PINNED")
                        .padding(.top, 14)

                    ForEach(store.pinnedFolders, id: \.self) { url in
                        sidebarRow(
                            name: url.lastPathComponent.isEmpty ? "/" : url.lastPathComponent,
                            icon: "pin.fill",
                            url: url,
                            isPinned: true
                        )
                    }
                }

                sectionHeader("VOLUMES")
                    .padding(.top, 14)

                ForEach(store.mountedVolumes, id: \.self) { vol in
                    let name = (try? vol.resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? vol.lastPathComponent
                    sidebarRow(name: name, icon: "internaldrive", url: vol, isPinned: false)
                }
            }
            .padding(10)
        }
        .background(store.theme.sidebar.opacity(store.windowOpacity))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(store.theme.textSecondary.opacity(0.75))
            .padding(.horizontal, 8)
            .padding(.bottom, 2)
    }

    private func sidebarRow(name: String, icon: String, url: URL, isPinned: Bool) -> some View {
        let isActive = store.focusedPane.currentURL.standardizedFileURL == url.standardizedFileURL
        return Button {
            store.navigateFocused(to: url)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.callout)
                    .foregroundStyle(isActive ? store.theme.accent : store.theme.textSecondary)
                    .frame(width: 18)
                Text(name)
                    .font(.callout.weight(isActive ? .semibold : .regular))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(isActive ? store.theme.selection : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open in \(store.terminalApp)") {
                FileOps.openInTerminal(url: url, preferredApp: store.terminalApp)
            }
            if isPinned {
                Button("Unpin from Sidebar") {
                    store.unpinFolder(url)
                }
            }
        }
        .dropDestination(for: DraggedFileBatch.self) { batches, _ in
            let urls = DraggedFileBatch.deduplicated(batches)
            guard !urls.isEmpty else { return false }
            let copy = NSEvent.modifierFlags.contains(.option)
            store.transferDropped(urls: urls, to: url, copy: copy)
            return true
        }
    }
}

struct WorkspaceView: View {
    @Bindable var store: DiverStore

    var body: some View {
        if let zoomed = store.zoomedPane {
            FilePaneView(pane: zoomed, store: store)
                .padding(8)
        } else {
            switch store.layoutMode {
            case .tile:
                TileNodeView(node: store.root, store: store)
                    .padding(8)
            case .scroll:
                ScrollWorkspaceView(store: store)
            case .float:
                FloatWorkspaceView(store: store)
            }
        }
    }
}

struct ScrollWorkspaceView: View {
    @Bindable var store: DiverStore
    @State private var dragStartWidths: [UUID: CGFloat] = [:]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 0) {
                    ForEach(store.root.allPanes) { pane in
                        FilePaneView(pane: pane, store: store)
                            .frame(width: pane.scrollWidth)
                            .id(pane.id)

                        SplitHandle(
                            axis: .horizontal,
                            theme: store.theme,
                            onDrag: { translation in
                                let base = dragStartWidths[pane.id] ?? pane.scrollWidth
                                if dragStartWidths[pane.id] == nil {
                                    dragStartWidths[pane.id] = pane.scrollWidth
                                }
                                store.setScrollWidth(for: pane.id, width: base + translation)
                            },
                            onDragEnd: {
                                dragStartWidths.removeValue(forKey: pane.id)
                            }
                        )
                    }
                }
                .padding(8)
            }
            .onChange(of: store.focusedPaneID) { _, newID in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(newID, anchor: .center)
                }
            }
        }
    }
}

struct FloatWorkspaceView: View {
    @Bindable var store: DiverStore

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(store.root.allPanes) { pane in
                    FloatingPaneWrapper(pane: pane, store: store, workspaceSize: geo.size)
                        .zIndex(pane.zIndex)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
    }
}

private struct FloatResizeHandle: View {
    let cursor: NSCursor
    let onDrag: (CGSize) -> Void
    let onDragEnd: () -> Void
    @State private var isHovering = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering && !isHovering {
                    isHovering = true
                    cursor.push()
                } else if !hovering && isHovering {
                    isHovering = false
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if isHovering {
                    isHovering = false
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        onDrag(value.translation)
                    }
                    .onEnded { _ in
                        onDragEnd()
                    }
            )
    }
}

struct FloatingPaneWrapper: View {
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    let workspaceSize: CGSize
    @State private var dragStartFrame: CGRect?

    private func withoutAnimation(_ updates: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            updates()
        }
    }

    private func handleMove(translation: CGSize) {
        let base: CGRect
        if let existing = dragStartFrame {
            base = existing
        } else {
            base = pane.floatFrame
            dragStartFrame = base
            withoutAnimation { store.focusPane(pane.id) }
        }
        withoutAnimation {
            pane.floatFrame = PaneState.movedFloatFrame(
                start: base,
                translation: translation,
                workspaceSize: workspaceSize
            )
        }
    }

    private func handleResize(edge: FloatResizeEdge, translation: CGSize) {
        let base: CGRect
        if let existing = dragStartFrame {
            base = existing
        } else {
            base = pane.floatFrame
            dragStartFrame = base
            withoutAnimation { store.focusPane(pane.id) }
        }
        withoutAnimation {
            pane.floatFrame = PaneState.resizedFloatFrame(
                start: base,
                edge: edge,
                translation: translation,
                workspaceSize: workspaceSize
            )
        }
    }

    var body: some View {
        let frame = pane.floatFrame

        ZStack {
            FilePaneView(pane: pane, store: store)
                .shadow(color: .black.opacity(0.45), radius: 14, y: 6)

            // Titlebar drag area (leaves trailing space for zoom/close buttons)
            VStack {
                Color.clear
                    .frame(height: 28)
                    .padding(.leading, 8)
                    .padding(.trailing, 36)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .onChanged { value in
                                handleMove(translation: value.translation)
                            }
                            .onEnded { _ in
                                dragStartFrame = nil
                            }
                    )
                Spacer()
            }

            // Left edge resize handle
            HStack {
                FloatResizeHandle(
                    cursor: .resizeLeftRight,
                    onDrag: { handleResize(edge: .left, translation: $0) },
                    onDragEnd: { dragStartFrame = nil }
                )
                .frame(width: 7)
                .padding(.top, 28)
                .padding(.bottom, 14)
                Spacer()
            }

            // Right edge resize handle
            HStack {
                Spacer()
                FloatResizeHandle(
                    cursor: .resizeLeftRight,
                    onDrag: { handleResize(edge: .right, translation: $0) },
                    onDragEnd: { dragStartFrame = nil }
                )
                .frame(width: 7)
                .padding(.top, 28)
                .padding(.bottom, 14)
            }

            // Bottom edge resize handle
            VStack {
                Spacer()
                FloatResizeHandle(
                    cursor: .resizeUpDown,
                    onDrag: { handleResize(edge: .bottom, translation: $0) },
                    onDragEnd: { dragStartFrame = nil }
                )
                .frame(height: 7)
                .padding(.horizontal, 14)
            }

            // Bottom-left corner resize handle
            VStack {
                Spacer()
                HStack {
                    FloatResizeHandle(
                        cursor: .crosshair,
                        onDrag: { handleResize(edge: .bottomLeft, translation: $0) },
                        onDragEnd: { dragStartFrame = nil }
                    )
                    .frame(width: 16, height: 16)
                    Spacer()
                }
            }

            // Bottom-right corner resize handle + subtle grip indicator
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    ZStack(alignment: .bottomTrailing) {
                        FloatResizeHandle(
                            cursor: .crosshair,
                            onDrag: { handleResize(edge: .bottomRight, translation: $0) },
                            onDragEnd: { dragStartFrame = nil }
                        )
                        .frame(width: 18, height: 18)

                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(store.theme.textSecondary.opacity(0.65))
                            .padding(5)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .frame(width: max(280, frame.width), height: max(220, frame.height))
        .offset(x: frame.origin.x, y: frame.origin.y)
        .transaction { transaction in
            if dragStartFrame != nil {
                transaction.disablesAnimations = true
            }
        }
    }
}

struct TileNodeView: View {
    let node: TileNode
    @Bindable var store: DiverStore
    @State private var dragStartFirstSize: CGFloat?

    var body: some View {
        switch node {
        case .leaf(let pane):
            FilePaneView(pane: pane, store: store)

        case .split(let splitID, let axis, let ratio, let first, let second):
            GeometryReader { geo in
                let total = axis == .horizontal ? geo.size.width : geo.size.height
                let handleSize: CGFloat = 8
                let usable = max(1, total - handleSize)
                let firstSize = max(120, usable * ratio)

                if axis == .horizontal {
                    HStack(spacing: 0) {
                        TileNodeView(node: first, store: store)
                            .frame(width: firstSize)
                        SplitHandle(
                            axis: .horizontal,
                            theme: store.theme,
                            onDrag: { translation in
                                let base = dragStartFirstSize ?? firstSize
                                if dragStartFirstSize == nil { dragStartFirstSize = firstSize }
                                let newRatio = (base + translation) / usable
                                store.root = store.root.updatingRatio(splitID: splitID, newRatio: newRatio)
                            },
                            onDragEnd: {
                                dragStartFirstSize = nil
                            }
                        )
                        TileNodeView(node: second, store: store)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 0) {
                        TileNodeView(node: first, store: store)
                            .frame(height: firstSize)
                        SplitHandle(
                            axis: .vertical,
                            theme: store.theme,
                            onDrag: { translation in
                                let base = dragStartFirstSize ?? firstSize
                                if dragStartFirstSize == nil { dragStartFirstSize = firstSize }
                                let newRatio = (base + translation) / usable
                                store.root = store.root.updatingRatio(splitID: splitID, newRatio: newRatio)
                            },
                            onDragEnd: {
                                dragStartFirstSize = nil
                            }
                        )
                        TileNodeView(node: second, store: store)
                            .frame(maxHeight: .infinity)
                    }
                }
            }
        }
    }
}

struct SplitHandle: View {
    let axis: SplitAxis
    let theme: DiverTheme
    let onDrag: (CGFloat) -> Void
    let onDragEnd: () -> Void
    @State private var isHovering = false
    @State private var isDragging = false

    private var isActive: Bool { isHovering || isDragging }

    var body: some View {
        ZStack {
            Color.clear
            if isDragging {
                Rectangle()
                    .fill(theme.accent.opacity(0.35))
                    .frame(
                        width: axis == .horizontal ? 2 : nil,
                        height: axis == .horizontal ? nil : 2
                    )
            }
            Capsule()
                .fill(isActive ? theme.accent : theme.border)
                .frame(
                    width: axis == .horizontal ? (isActive ? 3 : 2) : (isActive ? 44 : 32),
                    height: axis == .horizontal ? (isActive ? 44 : 32) : (isActive ? 3 : 2)
                )
        }
        .frame(
            width: axis == .horizontal ? 8 : nil,
            height: axis == .horizontal ? nil : 8
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering && !isHovering {
                isHovering = true
                (axis == .horizontal ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).push()
            } else if !hovering && isHovering {
                isHovering = false
                NSCursor.pop()
            }
        }
        .onDisappear {
            if isHovering {
                isHovering = false
                NSCursor.pop()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if !isDragging { isDragging = true }
                    onDrag(axis == .horizontal ? value.translation.width : value.translation.height)
                }
                .onEnded { _ in
                    isDragging = false
                    onDragEnd()
                }
        )
    }
}

private struct ItemFramePreferenceKey: PreferenceKey {
    static var defaultValue: [URL: CGRect] = [:]
    static func reduce(value: inout [URL: CGRect], nextValue: () -> [URL: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private func dragBatch(for item: FileItem, in pane: PaneState) -> DraggedFileBatch {
    if pane.selectedIDs.contains(item.url) {
        let urls = pane.selectedItems.map(\.url)
        return DraggedFileBatch(urls: urls.isEmpty ? [item.url] : urls)
    }
    return DraggedFileBatch(urls: [item.url])
}

struct FilePaneView: View {
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    @State private var isDropTargeted = false
    @State private var isPaneHovering = false
    @State private var itemFrames: [URL: CGRect] = [:]
    @State private var marqueeStart: CGPoint?
    @State private var marqueeCurrent: CGPoint?
    @State private var marqueeBaseSelection: Set<URL> = []

    private var isFocused: Bool { store.focusedPaneID == pane.id }
    private var contentCoordinateSpace: String { "pane-content-\(pane.id.uuidString)" }

    private var marqueeRect: CGRect? {
        guard let start = marqueeStart, let current = marqueeCurrent else { return nil }
        return CGRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(pane.currentURL.lastPathComponent.isEmpty ? "/" : pane.currentURL.lastPathComponent)
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isFocused ? store.theme.textPrimary : store.theme.textSecondary)
                    .lineLimit(1)

                Spacer()

                if store.zoomedPaneID == pane.id {
                    Button {
                        withAnimation(.spring(duration: 0.22)) { store.zoomedPaneID = nil }
                    } label: {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(store.theme.accent)
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .help("Unzoom Space (⌘⇧↩)")
                }

                if store.paneCount > 1 {
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { store.closePane(pane.id) }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(store.theme.textSecondary)
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .opacity(isPaneHovering ? 1.0 : 0.0)
                    .allowsHitTesting(isPaneHovering)
                    .help("Close Space (⌘W)")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(store.theme.surface)

            GeometryReader { scrollGeo in
                ScrollViewReader { scrollProxy in
                    ScrollView {
                        ZStack(alignment: .topLeading) {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    store.focusPane(pane.id)
                                    pane.clearSelection()
                                }

                            if let error = pane.loadError {
                                VStack(spacing: 12) {
                                    Image(systemName: "lock.slash")
                                        .font(.system(size: 28, weight: .light))
                                        .foregroundStyle(store.theme.textSecondary.opacity(0.75))
                                    Text("Unable to read folder")
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(store.theme.textPrimary)
                                    Text(error)
                                        .font(.caption)
                                        .foregroundStyle(store.theme.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: 300)

                                    HStack(spacing: 8) {
                                        Button {
                                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
                                                NSWorkspace.shared.open(url)
                                            }
                                        } label: {
                                            Label("Open System Settings", systemImage: "gearshape")
                                                .font(.caption.weight(.semibold))
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(store.theme.accent)
                                                .foregroundStyle(store.theme.accentForeground)
                                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                        }
                                        .buttonStyle(.plain)

                                        Button("Retry") {
                                            pane.reload(
                                                showHidden: store.showHiddenFiles,
                                                sortBy: store.sortOrder,
                                                ascending: store.sortAscending
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(store.theme.surface)
                                        .foregroundStyle(store.theme.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                                    }
                                    .padding(.top, 2)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 64)
                            } else if pane.filteredItems.isEmpty && !pane.isLoading {
                                VStack(spacing: 8) {
                                    Image(systemName: pane.searchQuery.isEmpty ? "folder" : "magnifyingglass")
                                        .font(.system(size: 26, weight: .light))
                                        .foregroundStyle(store.theme.textSecondary.opacity(0.6))
                                    Text(pane.searchQuery.isEmpty ? "Empty Folder" : "No matches for \"\(pane.searchQuery)\"")
                                        .font(.callout)
                                        .foregroundStyle(store.theme.textSecondary)
                                    if !pane.searchQuery.isEmpty {
                                        Button("Clear Filter") {
                                            pane.searchQuery = ""
                                        }
                                        .buttonStyle(.plain)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(store.theme.accent)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 64)
                            } else if pane.viewMode == .grid {
                                let cols = [GridItem(.adaptive(minimum: store.iconSize + 36, maximum: store.iconSize + 54), spacing: 10)]
                                LazyVGrid(columns: cols, spacing: 10) {
                                    ForEach(pane.filteredItems) { item in
                                        FileGridCell(item: item, pane: pane, store: store, coordinateSpace: contentCoordinateSpace)
                                            .id(item.url)
                                    }
                                }
                                .padding(10)
                            } else {
                                LazyVStack(spacing: 2) {
                                    ForEach(pane.filteredItems) { item in
                                        FileListRow(item: item, pane: pane, store: store, coordinateSpace: contentCoordinateSpace)
                                            .id(item.url)
                                    }
                                }
                                .padding(8)
                            }

                            if let rect = marqueeRect, rect.width > 2 || rect.height > 2 {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(store.theme.accent.opacity(0.14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3)
                                            .stroke(store.theme.accent.opacity(0.85), lineWidth: 1)
                                    )
                                    .frame(width: rect.width, height: rect.height)
                                    .offset(x: rect.minX, y: rect.minY)
                                    .allowsHitTesting(false)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: scrollGeo.size.height, alignment: .topLeading)
                        .coordinateSpace(name: contentCoordinateSpace)
                        .onPreferenceChange(ItemFramePreferenceKey.self) { frames in
                            itemFrames = frames
                        }
                        .gesture(
                            DragGesture(minimumDistance: 6, coordinateSpace: .named(contentCoordinateSpace))
                                .onChanged { value in
                                    if marqueeStart == nil {
                                        store.focusPane(pane.id)
                                        marqueeStart = value.startLocation
                                        marqueeBaseSelection = pane.selectedIDs
                                    }
                                    marqueeCurrent = value.location
                                    if let rect = marqueeRect {
                                        let mods = NSEvent.modifierFlags
                                        pane.applyMarqueeSelection(
                                            rect: rect,
                                            itemFrames: itemFrames,
                                            baseSelection: marqueeBaseSelection,
                                            additive: mods.contains(.shift),
                                            toggle: mods.contains(.command)
                                        )
                                    }
                                }
                                .onEnded { _ in
                                    marqueeStart = nil
                                    marqueeCurrent = nil
                                    marqueeBaseSelection = []
                                }
                        )
                    }
                    .onChange(of: pane.lastSelectedURL) { _, newURL in
                        if let newURL, marqueeStart == nil {
                            withAnimation(.easeOut(duration: 0.12)) {
                                scrollProxy.scrollTo(newURL)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(store.theme.surface)
            .contextMenu {
                Button("New Folder") {
                    store.focusPane(pane.id)
                    store.createNewFolder(in: pane)
                }
                if store.canPasteFiles {
                    Button(store.clipboardIsCut && !store.clipboardURLs.isEmpty ? "Move \(store.clipboardURLs.count) Item(s) Here" : "Paste") {
                        store.focusPane(pane.id)
                        store.paste(into: pane)
                    }
                    if !store.clipboardIsCut {
                        Button("Move Items Here (⌘⌥V)") {
                            store.focusPane(pane.id)
                            store.paste(into: pane, forceMove: true)
                        }
                    }
                }
                Divider()
                Button("Open in \(store.terminalApp)") {
                    FileOps.openInTerminal(url: pane.currentURL, preferredApp: store.terminalApp)
                }
                Button("Pin Folder to Sidebar") {
                    store.pinFolder(pane.currentURL)
                }
                Button(store.showHiddenFiles ? "Hide Hidden Files" : "Show Hidden Files") {
                    store.showHiddenFiles.toggle()
                    store.reloadAllPanes()
                    store.saveConfig()
                }
                Button("Reveal in Finder") {
                    FileOps.revealInFinder(urls: [pane.currentURL])
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    isDropTargeted ? store.theme.folderAccent : (isFocused ? store.theme.accent : store.theme.border),
                    lineWidth: isDropTargeted ? 1.5 : 1
                )
        )
        .onHover { hovering in
            isPaneHovering = hovering
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { store.paneSizes[pane.id] = geo.size }
                    .onChange(of: geo.size) { _, newSize in store.paneSizes[pane.id] = newSize }
            }
        )
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { store.focusPane(pane.id) })
        .dropDestination(for: DraggedFileBatch.self) { batches, _ in
            let urls = DraggedFileBatch.deduplicated(batches)
            guard !urls.isEmpty else { return false }
            let copy = NSEvent.modifierFlags.contains(.option)
            store.transferDropped(urls: urls, to: pane.currentURL, copy: copy)
            return true
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
    }
}

struct FileGridCell: View {
    let item: FileItem
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    let coordinateSpace: String
    @State private var isDropTargeted = false
    @FocusState private var isRenameFocused: Bool

    private var isSelected: Bool { pane.selectedIDs.contains(item.url) }
    private var isRenaming: Bool { store.renamingURL == item.url }

    var body: some View {
        VStack(spacing: 6) {
            DiverFileIcon(
                item: item,
                style: store.iconStyle,
                size: store.iconSize,
                theme: store.theme,
                showThumbnails: store.showThumbnails
            )
            .opacity(item.isHidden ? 0.55 : 1.0)

            if isRenaming {
                TextField("", text: $store.renameDraft)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .focused($isRenameFocused)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(store.theme.background)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(store.theme.accent, lineWidth: 1))
                    .onAppear { isRenameFocused = true }
                    .onChange(of: isRenameFocused) { wasFocused, nowFocused in
                        if wasFocused && !nowFocused && isRenaming {
                            store.commitRename()
                        }
                    }
                    .onSubmit { store.commitRename() }
                    .onExitCommand { store.cancelRename() }
            } else {
                Text(item.name)
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(isSelected ? store.theme.accent : store.theme.textPrimary)
                    .opacity(item.isHidden ? 0.55 : 1.0)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isDropTargeted ? store.theme.folderAccent.opacity(0.25) : (isSelected ? store.theme.selection : .clear))
        )
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: ItemFramePreferenceKey.self,
                    value: [item.url: geo.frame(in: .named(coordinateSpace))]
                )
            }
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if NSApp.currentEvent?.clickCount == 2 {
                if item.isDirectory && NSEvent.modifierFlags.contains(.command) {
                    store.focusPane(pane.id)
                    withAnimation(.spring(duration: 0.22)) { store.addSpace(at: item.url) }
                } else {
                    openItem()
                }
            } else {
                store.focusPane(pane.id)
                pane.select(item: item)
            }
        }
        .contextMenu { itemContextMenu(item: item, pane: pane, store: store) }
        .draggable(dragBatch(for: item, in: pane)) {
            let batch = dragBatch(for: item, in: pane)
            HStack(spacing: 6) {
                Image(systemName: batch.urls.count > 1 ? "doc.on.doc.fill" : item.sfSymbol)
                    .foregroundStyle(store.theme.accent)
                Text(batch.urls.count > 1 ? "\(batch.urls.count) items" : item.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.theme.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(store.theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.accent, lineWidth: 1))
        }
        .dropDestination(for: DraggedFileBatch.self) { batches, _ in
            guard item.isDirectory else { return false }
            let urls = DraggedFileBatch.deduplicated(batches)
            guard !urls.isEmpty else { return false }
            let copy = NSEvent.modifierFlags.contains(.option)
            store.transferDropped(urls: urls, to: item.url, copy: copy)
            return true
        } isTargeted: { targeted in
            if item.isDirectory { isDropTargeted = targeted }
        }
    }

    private func openItem() {
        store.focusPane(pane.id)
        if item.isDirectory {
            store.navigate(pane, to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }
}

struct FileListRow: View {
    let item: FileItem
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    let coordinateSpace: String
    @State private var isDropTargeted = false
    @FocusState private var isRenameFocused: Bool

    private var isSelected: Bool { pane.selectedIDs.contains(item.url) }
    private var isRenaming: Bool { store.renamingURL == item.url }

    var body: some View {
        HStack(spacing: 10) {
            DiverFileIcon(
                item: item,
                style: store.iconStyle,
                size: 18,
                theme: store.theme,
                showThumbnails: false
            )
            .opacity(item.isHidden ? 0.55 : 1.0)

            if isRenaming {
                TextField("", text: $store.renameDraft)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .focused($isRenameFocused)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(store.theme.background)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(store.theme.accent, lineWidth: 1))
                    .onAppear { isRenameFocused = true }
                    .onChange(of: isRenameFocused) { wasFocused, nowFocused in
                        if wasFocused && !nowFocused && isRenaming {
                            store.commitRename()
                        }
                    }
                    .onSubmit { store.commitRename() }
                    .onExitCommand { store.cancelRename() }
            } else {
                Text(item.name)
                    .font(.callout)
                    .lineLimit(1)
                    .opacity(item.isHidden ? 0.55 : 1.0)
            }

            Spacer()

            Text(item.modifiedDate.formatted(date: .abbreviated, time: .omitted))
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(store.theme.textSecondary.opacity(0.75))
                .frame(width: 82, alignment: .trailing)

            if !item.isDirectory {
                Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary)
                    .frame(width: 68, alignment: .trailing)
            } else {
                Text("—")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary.opacity(0.5))
                    .frame(width: 68, alignment: .trailing)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isDropTargeted ? store.theme.folderAccent.opacity(0.25) : (isSelected ? store.theme.selection : .clear))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: ItemFramePreferenceKey.self,
                    value: [item.url: geo.frame(in: .named(coordinateSpace))]
                )
            }
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if NSApp.currentEvent?.clickCount == 2 {
                store.focusPane(pane.id)
                if item.isDirectory {
                    if NSEvent.modifierFlags.contains(.command) {
                        withAnimation(.spring(duration: 0.22)) { store.addSpace(at: item.url) }
                    } else {
                        store.navigate(pane, to: item.url)
                    }
                } else {
                    NSWorkspace.shared.open(item.url)
                }
            } else {
                store.focusPane(pane.id)
                pane.select(item: item)
            }
        }
        .contextMenu { itemContextMenu(item: item, pane: pane, store: store) }
        .draggable(dragBatch(for: item, in: pane)) {
            let batch = dragBatch(for: item, in: pane)
            HStack(spacing: 6) {
                Image(systemName: batch.urls.count > 1 ? "doc.on.doc.fill" : item.sfSymbol)
                    .foregroundStyle(store.theme.accent)
                Text(batch.urls.count > 1 ? "\(batch.urls.count) items" : item.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.theme.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(store.theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.accent, lineWidth: 1))
        }
        .dropDestination(for: DraggedFileBatch.self) { batches, _ in
            guard item.isDirectory else { return false }
            let urls = DraggedFileBatch.deduplicated(batches)
            guard !urls.isEmpty else { return false }
            let copy = NSEvent.modifierFlags.contains(.option)
            store.transferDropped(urls: urls, to: item.url, copy: copy)
            return true
        } isTargeted: { targeted in
            if item.isDirectory { isDropTargeted = targeted }
        }
    }
}

@ViewBuilder
private func itemContextMenu(item: FileItem, pane: PaneState, store: DiverStore) -> some View {
    let isMulti = pane.selectedIDs.contains(item.url) && pane.selectedIDs.count > 1
    let count = isMulti ? pane.selectedIDs.count : 1
    let suffix = isMulti ? " (\(count) Items)" : ""

    Button("Open") {
        store.focusPane(pane.id)
        if item.isDirectory {
            store.navigate(pane, to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    if item.isDirectory {
        Button("Open in New Space") {
            store.focusPane(pane.id)
            withAnimation(.spring(duration: 0.22)) { store.addSpace(at: item.url) }
        }
    }

    Button("QuickLook") {
        let urls = isMulti ? pane.selectedItems.map(\.url) : [item.url]
        QuickLookCoordinator.shared.toggle(urls: urls)
    }

    Divider()

    Button("Rename") {
        store.focusPane(pane.id)
        pane.selectedIDs = [item.url]
        pane.lastSelectedURL = item.url
        pane.selectionAnchorURL = item.url
        store.beginRename(url: item.url, in: pane.id)
    }

    Button("Duplicate\(suffix)") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
            pane.lastSelectedURL = item.url
            pane.selectionAnchorURL = item.url
        }
        store.duplicateSelection(in: pane)
    }

    Button("Copy\(suffix)") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
            pane.lastSelectedURL = item.url
            pane.selectionAnchorURL = item.url
        }
        store.copySelection(from: pane)
    }

    Button("Cut\(suffix)") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
            pane.lastSelectedURL = item.url
            pane.selectionAnchorURL = item.url
        }
        store.cutSelection(from: pane)
    }

    Divider()

    Button("Copy Path") {
        FileOps.copyPathToPasteboard(item.url)
    }

    if item.isDirectory {
        Button("Pin Folder to Sidebar") {
            store.pinFolder(item.url)
        }
    }

    Button("Open in \(store.terminalApp)") {
        FileOps.openInTerminal(url: item.url, preferredApp: store.terminalApp)
    }

    Button("Reveal in Finder") {
        let urls = isMulti ? pane.selectedItems.map(\.url) : [item.url]
        FileOps.revealInFinder(urls: urls)
    }

    Divider()

    Button("Move to Trash\(suffix)", role: .destructive) {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
            pane.lastSelectedURL = item.url
            pane.selectionAnchorURL = item.url
        }
        store.trashSelection(in: pane)
    }
}

struct DiverFileIcon: View {
    let item: FileItem
    let style: IconStyle
    let size: CGFloat
    let theme: DiverTheme
    var showThumbnails: Bool = false

    @State private var cache = ThumbnailCache.shared

    var body: some View {
        Group {
            if showThumbnails, item.supportsThumbnail, let thumb = cache.cachedThumbnail(for: item.url) {
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: max(6, size * 0.14)))
                        .overlay(
                            RoundedRectangle(cornerRadius: max(6, size * 0.14))
                                .stroke(theme.border, lineWidth: 1)
                        )

                    if item.isVideo {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: max(14, size * 0.3)))
                            .foregroundStyle(.white, Color.black.opacity(0.65))
                            .padding(3)
                    }
                }
            } else {
                symbolIcon
            }
        }
        .task(id: "\(item.url.path)-\(showThumbnails)") {
            if showThumbnails && item.supportsThumbnail {
                cache.loadThumbnailIfNeeded(for: item.url, size: size * 2)
            }
        }
    }

    @ViewBuilder
    private var symbolIcon: some View {
        switch style {
        case .native:
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)

        case .tinted:
            Image(systemName: item.sfSymbol)
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.78, height: size * 0.78)
                .frame(width: size, height: size)
                .foregroundStyle(item.isDirectory ? theme.folderAccent : theme.textPrimary.opacity(0.85))

        case .neon:
            Image(systemName: item.isDirectory ? "folder" : item.sfSymbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.light)
                .frame(width: size * 0.76, height: size * 0.76)
                .frame(width: size, height: size)
                .foregroundStyle(item.isDirectory ? theme.accent : theme.folderAccent)
                .shadow(color: (item.isDirectory ? theme.accent : theme.folderAccent).opacity(0.5), radius: 5)

        case .minimal:
            Image(systemName: item.sfSymbol)
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.74, height: size * 0.74)
                .frame(width: size, height: size)
                .foregroundStyle(theme.textSecondary)
        }
    }
}

struct DiverIconButtonStyle: ButtonStyle {
    let theme: DiverTheme
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout)
            .foregroundStyle(
                (configuration.isPressed || isActive) ? theme.accent : theme.textPrimary
            )
            .padding(6)
            .background(
                (configuration.isPressed || isActive) ? theme.selection : theme.background.opacity(0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct FileOperationHUDView: View {
    let operation: ActiveFileOperation
    let theme: DiverTheme
    let onCancel: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(theme.accent)
                        Text(operation.isCancelling ? "Cancelling…" : operation.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(operation.completedItems)/\(operation.totalItems)")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(theme.textSecondary)
                        Button {
                            onCancel()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.callout)
                                .foregroundStyle(theme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .help("Cancel operation")
                        .disabled(operation.isCancelling)
                    }

                    ProgressView(value: operation.progress)
                        .progressViewStyle(.linear)
                        .tint(theme.accent)

                    if !operation.currentItemName.isEmpty {
                        Text(operation.currentItemName)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(width: 280)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 14, y: 6)
                .padding(.trailing, 18)
                .padding(.bottom, 18)
            }
        }
    }
}

struct FileConflictDialogView: View {
    let conflict: FileConflictPrompt
    let theme: DiverTheme
    let onResolve: (ConflictResolution, Bool) -> Void
    @State private var applyToAll: Bool = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title3)
                        .foregroundStyle(theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Item Already Exists")
                            .font(.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("\"\(conflict.destinationURL.lastPathComponent)\" already exists in \"\(conflict.destinationURL.deletingLastPathComponent().lastPathComponent)\".")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if conflict.remainingCount > 1 {
                    Toggle("Apply to all remaining items (\(conflict.remainingCount))", isOn: $applyToAll)
                        .font(.caption)
                        .foregroundStyle(theme.textPrimary)
                        .toggleStyle(.checkbox)
                }

                HStack(spacing: 8) {
                    Button("Cancel") {
                        onResolve(.cancel, false)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)

                    Spacer()

                    Button("Skip") {
                        onResolve(.skip, applyToAll)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(theme.background)
                    .foregroundStyle(theme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))

                    Button("Keep Both") {
                        onResolve(.keepBoth, applyToAll)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(theme.selection)
                    .foregroundStyle(theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.accent.opacity(0.6), lineWidth: 1))

                    Button("Replace") {
                        onResolve(.replace, applyToAll)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(theme.accent)
                    .foregroundStyle(theme.accentForeground)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
            }
            .padding(18)
            .frame(width: 420)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 24, y: 10)
        }
    }
}
