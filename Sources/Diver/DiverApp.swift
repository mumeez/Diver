import SwiftUI
import AppKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let cfg = DiverConfig.load()
        let icon = AppIconVariant(rawValue: cfg.appIconKey) ?? .swanOcean
        icon.applyToDock()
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
            MainWindowView(store: store)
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

                Button("Close Active Space") { store.closePane(store.focusedPaneID) }
                    .keyboardShortcut("w", modifiers: .command)
                    .disabled(store.paneCount <= 1)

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

            CommandMenu("File Ops") {
                Button("New Folder") { store.createNewFolder() }
                    .keyboardShortcut("n", modifiers: [.command, .shift])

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
        .background(WindowTranslucencyBridge(opacity: store.windowOpacity))
        .onAppear { installKeyMonitor() }
        .onDisappear { removeKeyMonitor() }
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Let text inputs, command palette, settings, and rename fields handle keys normally
            if store.showCommandPalette || store.showSettings || store.isEditingPath || store.renamingURL != nil {
                return event
            }
            if let firstResponder = NSApp.keyWindow?.firstResponder,
               firstResponder is NSTextView || firstResponder is NSTextField {
                return event
            }

            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard mods.isEmpty else { return event }

            switch event.keyCode {
            case 49: // Space -> QuickLook
                let urls = store.focusedPane.selectedItems.map(\.url)
                if !urls.isEmpty {
                    QuickLookCoordinator.shared.toggle(urls: urls)
                    return nil
                }
            case 126: // Up arrow
                let cols = store.gridColumnCount(for: store.focusedPane)
                store.focusedPane.moveSelection(delta: -cols)
                return nil
            case 125: // Down arrow
                let cols = store.gridColumnCount(for: store.focusedPane)
                store.focusedPane.moveSelection(delta: cols)
                return nil
            case 123: // Left arrow
                store.focusedPane.moveSelection(delta: -1)
                return nil
            case 124: // Right arrow
                store.focusedPane.moveSelection(delta: 1)
                return nil
            case 36: // Return -> Open selected
                if let item = store.focusedPane.primarySelectedItem {
                    if item.isDirectory {
                        store.navigateFocused(to: item.url)
                    } else {
                        NSWorkspace.shared.open(item.url)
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
    @State private var showAppearancePopover = false
    @FocusState private var isPathFocused: Bool

    var body: some View {
        let pane = store.focusedPane
        HStack(spacing: 8) {
            Spacer().frame(width: 68)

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

            HStack(spacing: 2) {
                Button {
                    pane.goBack(showHidden: store.showHiddenFiles, sortBy: store.sortOrder, ascending: store.sortAscending)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!pane.canGoBack)
                .buttonStyle(DiverIconButtonStyle(theme: store.theme))

                Button {
                    pane.goForward(showHidden: store.showHiddenFiles, sortBy: store.sortOrder, ascending: store.sortAscending)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!pane.canGoForward)
                .buttonStyle(DiverIconButtonStyle(theme: store.theme))
            }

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
                }
                .layoutPriority(-1)
            }

            Spacer(minLength: 6)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(store.theme.textSecondary)
                TextField("Filter", text: Bindable(pane).searchQuery)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .frame(width: 96)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(store.theme.background.opacity(0.8))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))

            Button {
                store.showCommandPalette.toggle()
            } label: {
                Image(systemName: "command")
            }
            .help("Command Palette & Jump (⌘K)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme))

            Button {
                store.showHiddenFiles.toggle()
                store.reloadAllPanes()
                store.saveConfig()
            } label: {
                Image(systemName: store.showHiddenFiles ? "eye" : "eye.slash")
            }
            .help(store.showHiddenFiles ? "Hide Hidden Files (⌘⇧.)" : "Show Hidden Files (⌘⇧.)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme, isActive: store.showHiddenFiles))

            Menu {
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
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.callout)
                    .foregroundStyle(store.theme.textPrimary)
                    .padding(6)
                    .background(store.theme.background.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Sort by \(store.sortOrder.rawValue)")

            Button {
                pane.viewMode = (pane.viewMode == .grid) ? .list : .grid
            } label: {
                Image(systemName: pane.viewMode == .grid ? "list.bullet" : "square.grid.2x2")
            }
            .help("Toggle Grid / List View")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme))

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

            Button { showAppearancePopover.toggle() } label: {
                Image(systemName: "sparkles.rectangle.stack")
            }
            .help("Icon Style, Size & Thumbnails")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme))
            .popover(isPresented: $showAppearancePopover) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Icon Style")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(store.theme.textSecondary)

                    Picker("", selection: $store.iconStyle) {
                        ForEach(IconStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    .onChange(of: store.iconStyle) { _, _ in store.saveConfig() }

                    Divider()

                    HStack {
                        Text("Size")
                            .font(.caption)
                            .foregroundStyle(store.theme.textSecondary)
                        Slider(value: $store.iconSize, in: 32...84)
                            .tint(store.theme.accent)
                            .onChange(of: store.iconSize) { _, _ in store.scheduleSaveConfig() }
                    }

                    Toggle("Image & Video Thumbnails", isOn: $store.showThumbnails)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showThumbnails) { _, _ in store.saveConfig() }
                }
                .padding(14)
                .frame(width: 230)
                .background(store.theme.surface)
            }

            Menu {
                Section("Dark") {
                    ForEach(DiverTheme.darkThemes) { t in
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { store.setTheme(t) }
                        } label: {
                            HStack {
                                Text(t.name)
                                if t.id == store.theme.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Section("Light") {
                    ForEach(DiverTheme.lightThemes) { t in
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { store.setTheme(t) }
                        } label: {
                            HStack {
                                Text(t.name)
                                if t.id == store.theme.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(store.theme.accent)
                        .frame(width: 8, height: 8)
                    Text(store.theme.name)
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(store.theme.background)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button {
                withAnimation(.easeOut(duration: 0.15)) { store.showSettings.toggle() }
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Settings (⌘,)")
            .buttonStyle(DiverIconButtonStyle(theme: store.theme, isActive: store.showSettings))

            HStack(spacing: 0) {
                Button {
                    withAnimation(.spring(duration: 0.22)) { store.addSpace() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                        Text("Space")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 8)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .help("Add Space (⌘\\)")

                Rectangle()
                    .fill(store.theme.accentForeground.opacity(0.25))
                    .frame(width: 1, height: 16)

                Menu {
                    ForEach(LayoutMode.allCases) { mode in
                        Button {
                            withAnimation(.spring(duration: 0.22)) { store.setLayoutMode(mode) }
                        } label: {
                            Label(
                                mode.rawValue,
                                systemImage: store.layoutMode == mode ? "checkmark" : mode.icon
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: store.layoutMode.icon)
                            .font(.system(size: 10, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Window Mode: \(store.layoutMode.rawValue) (⌘⇧M)")
            }
            .background(store.theme.accent)
            .foregroundStyle(store.theme.accentForeground)
            .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(store.theme.surface.opacity(store.windowOpacity))
    }
}

struct BreadcrumbBar: View {
    let url: URL
    let theme: DiverTheme
    let onSelect: (URL) -> Void
    let onEditRequest: () -> Void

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
                    Button(seg.name) { onSelect(seg.url) }
                        .buttonStyle(.plain)
                        .font(.system(.callout, design: .rounded).weight(idx == segments.count - 1 ? .semibold : .regular))
                        .foregroundStyle(idx == segments.count - 1 ? theme.textPrimary : theme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(idx == segments.count - 1 ? theme.selection : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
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
        .dropDestination(for: URL.self) { urls, _ in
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
                .padding(6)
        } else {
            switch store.layoutMode {
            case .tile:
                TileNodeView(node: store.root, store: store)
                    .padding(6)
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

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 10) {
                    ForEach(store.root.allPanes) { pane in
                        FilePaneView(pane: pane, store: store)
                            .frame(width: pane.scrollWidth)
                            .id(pane.id)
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
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(store.root.allPanes) { pane in
                FloatingPaneWrapper(pane: pane, store: store)
                    .zIndex(pane.zIndex)
            }
        }
        .clipped()
    }
}

struct FloatingPaneWrapper: View {
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    @State private var dragOffset: CGSize = .zero
    @State private var resizeDelta: CGSize = .zero

    var body: some View {
        let width = max(260, pane.floatFrame.width + resizeDelta.width)
        let height = max(200, pane.floatFrame.height + resizeDelta.height)

        ZStack(alignment: .bottomTrailing) {
            FilePaneView(pane: pane, store: store)
                .shadow(color: .black.opacity(0.45), radius: 14, y: 6)

            VStack {
                Color.clear
                    .frame(height: 28)
                    .padding(.trailing, 28)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                store.focusPane(pane.id)
                                dragOffset = value.translation
                            }
                            .onEnded { value in
                                pane.floatFrame.origin.x = max(0, pane.floatFrame.origin.x + value.translation.width)
                                pane.floatFrame.origin.y = max(0, pane.floatFrame.origin.y + value.translation.height)
                                dragOffset = .zero
                            }
                    )
                Spacer()
            }

            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(store.theme.textSecondary.opacity(0.7))
                .padding(6)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            store.focusPane(pane.id)
                            resizeDelta = value.translation
                        }
                        .onEnded { value in
                            pane.floatFrame.size.width = max(260, pane.floatFrame.size.width + value.translation.width)
                            pane.floatFrame.size.height = max(200, pane.floatFrame.size.height + value.translation.height)
                            resizeDelta = .zero
                        }
                )
        }
        .frame(width: width, height: height)
        .offset(
            x: pane.floatFrame.origin.x + dragOffset.width,
            y: pane.floatFrame.origin.y + dragOffset.height
        )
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
                let handleSize: CGFloat = 6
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

    var body: some View {
        ZStack {
            Color.clear
            Capsule()
                .fill(isHovering ? theme.accent : theme.border)
                .frame(
                    width: axis == .horizontal ? 2 : 32,
                    height: axis == .horizontal ? 32 : 2
                )
        }
        .frame(
            width: axis == .horizontal ? 6 : nil,
            height: axis == .horizontal ? nil : 6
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
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    onDrag(axis == .horizontal ? value.translation.width : value.translation.height)
                }
                .onEnded { _ in
                    onDragEnd()
                }
        )
    }
}

struct FilePaneView: View {
    @Bindable var pane: PaneState
    @Bindable var store: DiverStore
    @State private var isDropTargeted = false

    private var isFocused: Bool { store.focusedPaneID == pane.id }

    private var selectionSummary: String {
        let selected = pane.selectedItems
        if selected.isEmpty {
            return "\(pane.filteredItems.count) items"
        }
        let totalBytes = selected.filter { !$0.isDirectory }.reduce(Int64(0)) { $0 + $1.size }
        if totalBytes > 0 {
            let formatted = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            return "\(selected.count) of \(pane.filteredItems.count) selected · \(formatted)"
        }
        return "\(selected.count) of \(pane.filteredItems.count) selected"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isFocused ? store.theme.accent : store.theme.border)
                    .frame(width: 7, height: 7)

                Text(pane.currentURL.lastPathComponent.isEmpty ? "/" : pane.currentURL.lastPathComponent)
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(isFocused ? store.theme.textPrimary : store.theme.textSecondary)
                    .lineLimit(1)

                Text("· \(pane.filteredItems.count) items")
                    .font(.caption2)
                    .foregroundStyle(store.theme.textSecondary.opacity(0.8))

                Spacer()

                if store.zoomedPaneID == pane.id {
                    Button {
                        withAnimation(.spring(duration: 0.22)) { store.zoomedPaneID = nil }
                    } label: {
                        Text("ZOOMED")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(store.theme.accentForeground)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(store.theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                    .help("Click or press ⌘⇧↩ to unzoom")
                }

                if store.showHiddenFiles {
                    Text("DOTS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(store.theme.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(store.theme.selection)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }

                if store.paneCount > 1 {
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { store.closePane(pane.id) }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(store.theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(store.theme.surface.opacity(isFocused ? 1.0 : 0.65))

            ScrollViewReader { scrollProxy in
                ScrollView {
                    if let error = pane.loadError {
                        VStack(spacing: 10) {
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
                                .frame(maxWidth: 280)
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
                        let cols = [GridItem(.adaptive(minimum: store.iconSize + 44, maximum: store.iconSize + 64), spacing: 12)]
                        LazyVGrid(columns: cols, spacing: 14) {
                            ForEach(pane.filteredItems) { item in
                                FileGridCell(item: item, pane: pane, store: store)
                                    .id(item.url)
                            }
                        }
                        .padding(14)
                    } else {
                        LazyVStack(spacing: 2) {
                            ForEach(pane.filteredItems) { item in
                                FileListRow(item: item, pane: pane, store: store)
                                    .id(item.url)
                            }
                        }
                        .padding(8)
                    }
                }
                .onChange(of: pane.lastSelectedURL) { _, newURL in
                    if let newURL {
                        withAnimation(.easeOut(duration: 0.12)) {
                            scrollProxy.scrollTo(newURL)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(store.theme.surface.opacity(isFocused ? 0.55 : 0.35))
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

            HStack(spacing: 8) {
                Text(selectionSummary)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary.opacity(0.85))
                Spacer()
                if !store.clipboardURLs.isEmpty {
                    Text("\(store.clipboardIsCut ? "Cut" : "Copied"): \(store.clipboardURLs.count)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(store.theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(store.theme.surface.opacity(0.7))
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    isDropTargeted ? store.theme.folderAccent : (isFocused ? store.theme.accent : store.theme.border),
                    lineWidth: (isFocused || isDropTargeted) ? 1.5 : 1
                )
        )
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { store.paneSizes[pane.id] = geo.size }
                    .onChange(of: geo.size) { _, newSize in store.paneSizes[pane.id] = newSize }
            }
        )
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { store.focusPane(pane.id) })
        .dropDestination(for: URL.self) { urls, _ in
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
                    .opacity(item.isHidden ? 0.6 : 1.0)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isDropTargeted ? store.theme.folderAccent.opacity(0.25) : (isSelected ? store.theme.selection : .clear))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if NSApp.currentEvent?.clickCount == 2 {
                openItem()
            } else {
                store.focusPane(pane.id)
                pane.select(item: item)
            }
        }
        .contextMenu { itemContextMenu(item: item, pane: pane, store: store) }
        .draggable(item.url)
        .dropDestination(for: URL.self) { urls, _ in
            guard item.isDirectory else { return false }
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
                    .opacity(item.isHidden ? 0.6 : 1.0)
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
        .contentShape(Rectangle())
        .onTapGesture {
            if NSApp.currentEvent?.clickCount == 2 {
                store.focusPane(pane.id)
                if item.isDirectory {
                    store.navigate(pane, to: item.url)
                } else {
                    NSWorkspace.shared.open(item.url)
                }
            } else {
                store.focusPane(pane.id)
                pane.select(item: item)
            }
        }
        .contextMenu { itemContextMenu(item: item, pane: pane, store: store) }
        .draggable(item.url)
        .dropDestination(for: URL.self) { urls, _ in
            guard item.isDirectory else { return false }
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
    Button("Open") {
        store.focusPane(pane.id)
        if item.isDirectory {
            store.navigate(pane, to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    Button("QuickLook") {
        QuickLookCoordinator.shared.toggle(urls: [item.url])
    }

    Divider()

    Button("Rename") {
        store.focusPane(pane.id)
        pane.selectedIDs = [item.url]
        pane.lastSelectedURL = item.url
        store.beginRename(url: item.url, in: pane.id)
    }

    Button("Duplicate") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
        }
        store.duplicateSelection(in: pane)
    }

    Button("Copy") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
        }
        store.copySelection(from: pane)
    }

    Button("Cut") {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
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
        FileOps.revealInFinder(urls: [item.url])
    }

    Divider()

    Button("Move to Trash", role: .destructive) {
        store.focusPane(pane.id)
        if !pane.selectedIDs.contains(item.url) {
            pane.selectedIDs = [item.url]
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
