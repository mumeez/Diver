import SwiftUI
import AppKit

struct PaletteEntry: Identifiable {
    let title: String
    let subtitle: String
    let icon: String
    let category: String
    let action: () -> Void

    var id: String { "\(category)|\(title)|\(subtitle)" }
}

struct CommandPaletteView: View {
    @Bindable var store: DiverStore
    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @FocusState private var isSearchFocused: Bool

    private var allEntries: [PaletteEntry] {
        var entries: [PaletteEntry] = []

        // Actions
        entries.append(PaletteEntry(
            title: "New Folder",
            subtitle: "Create a folder in the active space (⌘⇧N)",
            icon: "folder.badge.plus",
            category: "Action"
        ) {
            store.createNewFolder()
        })

        entries.append(PaletteEntry(
            title: store.showHiddenFiles ? "Hide Hidden Files" : "Show Hidden Files",
            subtitle: "Toggle dotfiles visibility (⌘⇧.)",
            icon: store.showHiddenFiles ? "eye.slash" : "eye",
            category: "Action"
        ) {
            store.showHiddenFiles.toggle()
            store.reloadAllPanes()
            store.saveConfig()
        })

        entries.append(PaletteEntry(
            title: store.showPreview ? "Hide Preview Pane" : "Show Preview Pane",
            subtitle: "Toggle image/video/code inspector (⌘⇧P)",
            icon: "sidebar.right",
            category: "Action"
        ) {
            withAnimation(.easeOut(duration: 0.15)) {
                store.showPreview.toggle()
                store.saveConfig()
            }
        })

        entries.append(PaletteEntry(
            title: store.showSidebar ? "Hide Sidebar" : "Show Sidebar",
            subtitle: "Toggle left places sidebar (⌘B)",
            icon: "sidebar.left",
            category: "Action"
        ) {
            withAnimation(.easeOut(duration: 0.15)) {
                store.showSidebar.toggle()
                store.saveConfig()
            }
        })

        entries.append(PaletteEntry(
            title: "Add Space",
            subtitle: "Open selected folder or current directory in a new space (⌘\\)",
            icon: "plus.rectangle.on.rectangle",
            category: "Action"
        ) {
            withAnimation(.spring(duration: 0.22)) { store.addSpace() }
        })

        if let selected = store.focusedPane.primarySelectedItem, selected.isDirectory {
            entries.append(PaletteEntry(
                title: "Open \"\(selected.name)\" in New Space",
                subtitle: "Split workspace with selected folder (⌘\\ or ⌘-double-click)",
                icon: "folder.badge.plus",
                category: "Action"
            ) {
                withAnimation(.spring(duration: 0.22)) { store.addSpace(at: selected.url) }
            })
        }

        for mode in LayoutMode.allCases {
            entries.append(PaletteEntry(
                title: "Layout: \(mode.rawValue)",
                subtitle: store.layoutMode == mode ? "Active layout mode (⌘⇧M to cycle)" : "Switch workspace to \(mode.rawValue) mode (⌘⇧M)",
                icon: mode.icon,
                category: "Layout"
            ) {
                withAnimation(.spring(duration: 0.22)) { store.setLayoutMode(mode) }
            })
        }

        if store.paneCount > 1 {
            for dir in NavigationDirection.allCases {
                entries.append(PaletteEntry(
                    title: "Focus Pane \(dir.title)",
                    subtitle: "Move focus to adjacent space (⌘⌥\(dir.arrowSymbol))",
                    icon: "arrow.\(dir.rawValue).square",
                    category: "Space"
                ) {
                    withAnimation(.easeOut(duration: 0.14)) { store.focusPane(direction: dir) }
                })

                entries.append(PaletteEntry(
                    title: "Move / Swap Pane \(dir.title)",
                    subtitle: "Swap active space with neighbor (⌘⌥⇧\(dir.arrowSymbol))",
                    icon: "arrow.left.arrow.right.square",
                    category: "Space"
                ) {
                    withAnimation(.spring(duration: 0.22)) { store.swapFocusedPane(direction: dir) }
                })
            }
        }

        for order in SortOrder.allCases {
            entries.append(PaletteEntry(
                title: "Sort by \(order.rawValue)",
                subtitle: store.sortOrder == order ? "Active sort (\(store.sortAscending ? "Ascending" : "Descending")) — run again to flip" : "Sort files by \(order.rawValue)",
                icon: "arrow.up.arrow.down",
                category: "Sort"
            ) {
                if store.sortOrder == order {
                    store.sortAscending.toggle()
                } else {
                    store.sortOrder = order
                }
                store.reloadAllPanes()
                store.saveConfig()
            })
        }

        entries.append(PaletteEntry(
            title: "Toggle Split Direction",
            subtitle: "Flip active Dwindle split horizontal / vertical (⌘J)",
            icon: "arrow.triangle.2.circlepath",
            category: "Action"
        ) {
            withAnimation(.spring(duration: 0.22)) { store.toggleSplitDirection() }
        })

        entries.append(PaletteEntry(
            title: "Open in \(store.terminalApp)",
            subtitle: store.focusedPane.currentURL.path,
            icon: "terminal",
            category: "Action"
        ) {
            FileOps.openInTerminal(url: store.focusedPane.currentURL, preferredApp: store.terminalApp)
        })

        entries.append(PaletteEntry(
            title: "Pin Current Folder to Sidebar",
            subtitle: store.focusedPane.currentURL.path,
            icon: "pin",
            category: "Action"
        ) {
            store.pinFolder(store.focusedPane.currentURL)
        })

        entries.append(PaletteEntry(
            title: "Open Settings",
            subtitle: "Startup spaces, themes, app icon, opacity & keybinds (⌘,)",
            icon: "gearshape",
            category: "Action"
        ) {
            store.showSettings = true
        })

        entries.append(PaletteEntry(
            title: "Hot-Reload Config",
            subtitle: "Reload ~/.config/diver/config live (⌘⇧,)",
            icon: "arrow.clockwise",
            category: "Action"
        ) {
            store.reloadConfig(notify: true)
        })

        entries.append(PaletteEntry(
            title: store.zoomedPaneID == nil ? "Zoom Active Space" : "Unzoom Active Space",
            subtitle: "Temporarily maximize focused space (⌘⇧↩)",
            icon: "arrow.up.left.and.arrow.down.right",
            category: "Action"
        ) {
            withAnimation(.spring(duration: 0.22)) { store.toggleZoomActivePane() }
        })

        entries.append(PaletteEntry(
            title: "Open Diver Config File",
            subtitle: "~/.config/diver/config",
            icon: "doc.text",
            category: "Action"
        ) {
            store.saveConfig()
            NSWorkspace.shared.open(DiverConfig.configURL)
        })

        // Jump: Subfolders of current pane
        for sub in store.focusedPane.items where sub.isDirectory {
            entries.append(PaletteEntry(
                title: sub.name,
                subtitle: sub.url.path,
                icon: "folder.fill",
                category: "Folder"
            ) {
                store.navigateFocused(to: sub.url)
            })
        }

        // Jump: Recent + Pinned + Standard places
        let home = FileManager.default.homeDirectoryForCurrentUser
        var jumpURLs: [URL] = []
        jumpURLs.append(contentsOf: store.recentDirectories)
        jumpURLs.append(contentsOf: store.pinnedFolders)
        jumpURLs.append(contentsOf: [
            home,
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Documents"),
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent(".config"),
            URL(fileURLWithPath: "/Applications")
        ])

        var seen = Set<URL>()
        for url in jumpURLs {
            let std = url.standardizedFileURL
            guard !seen.contains(std) else { continue }
            seen.insert(std)
            entries.append(PaletteEntry(
                title: std.lastPathComponent.isEmpty ? "/" : std.lastPathComponent,
                subtitle: std.path,
                icon: "arrow.right.circle",
                category: "Jump"
            ) {
                store.navigateFocused(to: std)
            })
        }

        // Themes
        for t in DiverTheme.all {
            entries.append(PaletteEntry(
                title: "Theme: \(t.name)",
                subtitle: t.isLight ? "Light theme" : "Dark theme",
                icon: "paintpalette",
                category: "Theme"
            ) {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.setTheme(t)
                }
            })
        }

        return entries
    }

    private var filteredEntries: [PaletteEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Array(allEntries.prefix(30)) }
        let scored = allEntries.compactMap { entry -> (PaletteEntry, Int)? in
            let haystack = "\(entry.title) \(entry.subtitle) \(entry.category)"
            guard let score = fuzzyScore(query: trimmed, text: haystack) else { return nil }
            return (entry, score)
        }
        return scored.sorted { $0.1 > $1.1 }.prefix(30).map(\.0)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.body)
                        .foregroundStyle(store.theme.accent)

                    TextField("Jump to folder, switch theme, or run command...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .rounded))
                        .focused($isSearchFocused)
                        .onSubmit { executeSelected() }

                    Text("ESC")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(store.theme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(store.theme.background)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(store.theme.surface)

                Rectangle()
                    .fill(store.theme.border)
                    .frame(height: 1)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(filteredEntries.enumerated()), id: \.element.id) { idx, entry in
                                Button {
                                    execute(entry)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: entry.icon)
                                            .font(.callout)
                                            .foregroundStyle(idx == selectedIndex ? store.theme.accent : store.theme.textSecondary)
                                            .frame(width: 20)

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(entry.title)
                                                .font(.callout.weight(idx == selectedIndex ? .semibold : .regular))
                                                .foregroundStyle(store.theme.textPrimary)
                                                .lineLimit(1)
                                            Text(entry.subtitle)
                                                .font(.caption2)
                                                .foregroundStyle(store.theme.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }

                                        Spacer()

                                        Text(entry.category)
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundStyle(store.theme.textSecondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(store.theme.background.opacity(0.7))
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(idx == selectedIndex ? store.theme.selection : .clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        }
                        .padding(6)
                    }
                    .frame(maxHeight: 360)
                    .onChange(of: selectedIndex) { _, newIdx in
                        proxy.scrollTo(newIdx, anchor: .center)
                    }
                }
            }
            .frame(width: 560)
            .background(store.theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(store.theme.accent.opacity(0.6), lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 28, y: 12)
            .padding(.top, 70)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .onAppear {
            isSearchFocused = true
            selectedIndex = 0
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.upArrow) {
            if !filteredEntries.isEmpty {
                selectedIndex = max(0, selectedIndex - 1)
            }
            return .handled
        }
        .onKeyPress(.downArrow) {
            if !filteredEntries.isEmpty {
                selectedIndex = min(filteredEntries.count - 1, selectedIndex + 1)
            }
            return .handled
        }
        .onKeyPress(.escape) {
            close()
            return .handled
        }
    }

    private func executeSelected() {
        let list = filteredEntries
        guard !list.isEmpty else { return }
        let idx = min(max(selectedIndex, 0), list.count - 1)
        execute(list[idx])
    }

    private func execute(_ entry: PaletteEntry) {
        close()
        entry.action()
    }

    private func close() {
        store.showCommandPalette = false
    }

    private func fuzzyScore(query: String, text: String) -> Int? {
        let q = Array(query.lowercased())
        let t = Array(text.lowercased())
        var qi = 0
        var score = 0
        var streak = 0

        for ti in 0..<t.count where qi < q.count {
            if t[ti] == q[qi] {
                qi += 1
                streak += 1
                score += 10 + streak * 4
                if ti == 0 || t[ti - 1] == " " || t[ti - 1] == "/" {
                    score += 8
                }
            } else {
                streak = 0
            }
        }
        return qi == q.count ? score : nil
    }
}
