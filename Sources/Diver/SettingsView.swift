import SwiftUI
import AppKit

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case appearance = "Themes & Style"
    case appIcon = "App Icon"
    case keybinds = "Keybinds & Config"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .appearance: return "paintpalette"
        case .appIcon: return "app.badge"
        case .keybinds: return "keyboard"
        }
    }
}

struct SettingsView: View {
    @Bindable var store: DiverStore
    @State private var selectedTab: SettingsTab = .general
    @State private var showResetConfirmation: Bool = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { store.showSettings = false }

            HStack(spacing: 0) {
                // Left Settings Sidebar
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        if let url = store.appIcon.imageURL(), let img = NSImage(contentsOf: url) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Diver")
                                .font(.system(.callout, design: .rounded).weight(.bold))
                            Text("Settings")
                                .font(.caption2)
                                .foregroundStyle(store.theme.textSecondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                    ForEach(SettingsTab.allCases) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: tab.icon)
                                    .font(.callout)
                                    .foregroundStyle(selectedTab == tab ? store.theme.accent : store.theme.textSecondary)
                                    .frame(width: 18)
                                Text(tab.rawValue)
                                    .font(.callout.weight(selectedTab == tab ? .semibold : .regular))
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(selectedTab == tab ? store.theme.selection : .clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        store.showSettings = false
                    } label: {
                        Text("Done")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.theme.accent)
                            .foregroundStyle(store.theme.accentForeground)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                }
                .frame(width: 190)
                .background(store.theme.sidebar)

                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)

                // Right Content Area
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch selectedTab {
                        case .general:
                            generalTab
                        case .appearance:
                            appearanceTab
                        case .appIcon:
                            appIconTab
                        case .keybinds:
                            keybindsTab
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(store.theme.background)
            }
            .frame(width: 760, height: 540)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(store.theme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 30, y: 12)
        }
        .onKeyPress(.escape) {
            store.showSettings = false
            return .handled
        }
        .alert("Reset Diver to Defaults?", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                store.resetToDefaults()
                store.showToast("Settings reset to defaults")
            }
        } message: {
            Text("This will reset your theme, layout, startup spaces, and pinned sidebar folders in ~/.config/diver/config.")
        }
    }

    // MARK: - General & Startup

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("General & Startup", subtitle: "Configure how Diver opens and behaves by default.")

            settingsCard {
                settingRow("Spaces on Launch", subtitle: "How many spaces open automatically when Diver launches") {
                    Picker("", selection: $store.startupSpaces) {
                        ForEach(1...4, id: \.self) { count in
                            Text("\(count)").tag(count)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                    .onChange(of: store.startupSpaces) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Window Mode", subtitle: "Default workspace arrangement") {
                    Picker("", selection: $store.layoutMode) {
                        ForEach(LayoutMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                    .onChange(of: store.layoutMode) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Default View Mode", subtitle: "Grid icons or compact file list for new spaces") {
                    Picker("", selection: $store.defaultViewMode) {
                        Text("Grid").tag(ViewMode.grid)
                        Text("List").tag(ViewMode.list)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                    .onChange(of: store.defaultViewMode) { _, newMode in
                        for pane in store.root.allPanes { pane.viewMode = newMode }
                        store.saveConfig()
                    }
                }

                Divider().overlay(store.theme.border)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Startup Folder")
                        .font(.callout.weight(.medium))
                    HStack(spacing: 6) {
                        TextField("~", text: $store.startupPath)
                            .textFieldStyle(.plain)
                            .font(.system(.callout, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(store.theme.background)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            .onSubmit { store.saveConfig() }
                            .onChange(of: store.startupPath) { _, _ in store.scheduleSaveConfig() }

                        ForEach(["~", "~/Desktop", "~/Documents", "~/Downloads"], id: \.self) { preset in
                            Button(preset == "~" ? "Home" : String(preset.dropFirst(2))) {
                                store.startupPath = preset
                                store.saveConfig()
                            }
                            .buttonStyle(SettingsPillButtonStyle(theme: store.theme, active: store.startupPath == preset))
                        }
                    }
                }
            }

            settingsCard {
                settingRow("Show Hidden Files (Dotfiles)", subtitle: "Toggle anytime with ⌘⇧.") {
                    Toggle("", isOn: $store.showHiddenFiles)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showHiddenFiles) { _, _ in
                            store.reloadAllPanes()
                            store.saveConfig()
                        }
                }

                Divider().overlay(store.theme.border)

                settingRow("Show Places Sidebar", subtitle: "Toggle anytime with ⌘B") {
                    Toggle("", isOn: $store.showSidebar)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showSidebar) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Show Preview Inspector", subtitle: "Inline image, video & code preview (⌘⇧P)") {
                    Toggle("", isOn: $store.showPreview)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showPreview) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Image & Video Thumbnails", subtitle: "Render live previews in Grid view") {
                    Toggle("", isOn: $store.showThumbnails)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showThumbnails) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Return Key Renames (Finder Style)", subtitle: "Press Return to rename (⌘O / ⌘↓ to open). F2 always renames.") {
                    Toggle("", isOn: $store.returnKeyRenames)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.returnKeyRenames) { _, _ in store.saveConfig() }
                }
            }

            settingsCard {
                settingRow("Default Sort", subtitle: "Sort order for all spaces") {
                    HStack(spacing: 8) {
                        Picker("", selection: $store.sortOrder) {
                            ForEach(SortOrder.allCases) { order in
                                Text(order.rawValue).tag(order)
                            }
                        }
                        .frame(width: 140)
                        .onChange(of: store.sortOrder) { _, _ in
                            store.reloadAllPanes()
                            store.saveConfig()
                        }

                        Button {
                            store.sortAscending.toggle()
                            store.reloadAllPanes()
                            store.saveConfig()
                        } label: {
                            Image(systemName: store.sortAscending ? "arrow.up" : "arrow.down")
                                .font(.caption.weight(.semibold))
                                .padding(6)
                                .background(store.theme.background)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().overlay(store.theme.border)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Preferred Terminal App (⌘⇧T)")
                        .font(.callout.weight(.medium))
                    HStack(spacing: 6) {
                        ForEach(["Ghostty", "Rex", "Kitty", "WezTerm", "iTerm", "Terminal"], id: \.self) { app in
                            Button(app) {
                                store.terminalApp = app
                                store.saveConfig()
                            }
                            .buttonStyle(SettingsPillButtonStyle(theme: store.theme, active: store.terminalApp.lowercased() == app.lowercased()))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Appearance & Themes

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("Themes & Style", subtitle: "Curated dark & light palettes with Ghostty-style glass opacity.")

            VStack(alignment: .leading, spacing: 10) {
                Text("DARK")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    ForEach(DiverTheme.darkThemes) { t in
                        themeCard(t)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("LIGHT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    ForEach(DiverTheme.lightThemes) { t in
                        themeCard(t)
                    }
                }
            }

            settingsCard {
                settingRow("File Icon Style", subtitle: "Visual style for folders and file types") {
                    Picker("", selection: $store.iconStyle) {
                        ForEach(IconStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .frame(width: 170)
                    .onChange(of: store.iconStyle) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Grid Icon Size", subtitle: "\(Int(store.iconSize)) px") {
                    Slider(value: $store.iconSize, in: 32...84)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.iconSize) { _, _ in store.scheduleSaveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Window Opacity", subtitle: "\(Int(store.windowOpacity * 100))% — Ghostty / Kitty-style translucency") {
                    Slider(value: $store.windowOpacity, in: 0.78...1.0)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.windowOpacity) { _, _ in store.scheduleSaveConfig() }
                }
            }
        }
    }

    private func themeCard(_ t: DiverTheme) -> some View {
        let isSelected = t.id == store.theme.id
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) { store.setTheme(t) }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(t.accent).frame(width: 10, height: 10)
                    Circle().fill(t.folderAccent).frame(width: 10, height: 10)
                    Circle().fill(t.textPrimary).frame(width: 10, height: 10)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(t.accent)
                    }
                }
                Text(t.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(t.textPrimary)
                    .lineLimit(1)
            }
            .padding(10)
            .background(t.background)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(isSelected ? t.accent : t.border, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - App Icon Picker (Rex-style)

    private var appIconTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("App Icon", subtitle: "Pick your Diver Dock icon — updates immediately and persists to config.")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(AppIconVariant.allCases) { variant in
                    let isSelected = store.appIcon == variant
                    Button {
                        store.setAppIcon(variant)
                    } label: {
                        VStack(spacing: 10) {
                            if let url = variant.imageURL(), let img = NSImage(contentsOf: url) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 96, height: 96)
                            } else {
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(store.theme.surface)
                                    .frame(width: 96, height: 96)
                            }

                            HStack(spacing: 5) {
                                Text(variant.name)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(store.theme.textPrimary)
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(store.theme.accent)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(isSelected ? store.theme.selection : store.theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected ? store.theme.accent : store.theme.border, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Keybinds & Config

    private let shortcuts: [(String, String)] = [
        ("⌘K", "Command Palette & Fuzzy Jump"),
        ("⌘,", "Open Settings"),
        ("⌘⇧,", "Hot-Reload ~/.config/diver/config"),
        ("⌘\\", "Add Space (Dwindle / Scroll / Float)"),
        ("⌘J", "Toggle Split Direction (Dwindle)"),
        ("⌘⇧↩", "Zoom / Unzoom Active Space"),
        ("⌘⇧M", "Cycle Dwindle / Scroll / Float"),
        ("⌘- / ⌘=", "Narrow / Widen Column (Scroll Mode)"),
        ("⌘W", "Close Active Space (or Window on Last Space)"),
        ("⌘⌥← / → / ↑ / ↓", "Focus Adjacent Space (Dwindle / Scroll / Float)"),
        ("⌘⌥⇧← / → / ↑ / ↓", "Move / Swap Space with Neighbor"),
        ("⌘⇧[ / ]", "Previous / Next Space"),
        ("⌘[ / ]", "Back / Forward"),
        ("⌘↑ / ⌫", "Go to Enclosing Folder"),
        ("⌘L", "Edit Path Bar"),
        ("⌘B", "Toggle Places Sidebar"),
        ("⌘⇧P", "Toggle Preview Inspector"),
        ("⌘⇧.", "Toggle Hidden Files (Dotfiles)"),
        ("Space", "Native QuickLook Preview"),
        ("F2", "Rename Selected Item"),
        ("⌘O / ⌘↓", "Open Selected Item"),
        ("⌘Z / ⌘⇧Z", "Undo / Redo File Operation"),
        ("⌘C / ⌘X / ⌘V", "Copy / Cut / Paste"),
        ("⌘⌥V", "Move Copied Items Here (Finder Style)"),
        ("⌘⌫", "Move Selected Items to Trash"),
        ("⌘⇧N", "New Folder"),
        ("⌘⇧T", "Open in Preferred Terminal")
    ]

    private var keybindsTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("Keybinds & Config", subtitle: "Ghostty-style config at ~/.config/diver/config")

            HStack(spacing: 10) {
                Button {
                    store.saveConfig()
                    NSWorkspace.shared.open(DiverConfig.configURL)
                } label: {
                    Label("Open Config File", systemImage: "doc.text")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(store.theme.accent)
                        .foregroundStyle(store.theme.accentForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)

                Button {
                    store.reloadConfig(notify: true)
                } label: {
                    Label("Hot-Reload Config (⌘⇧,)", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(store.theme.surface)
                        .foregroundStyle(store.theme.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    showResetConfirmation = true
                } label: {
                    Text("Reset to Defaults")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .foregroundStyle(Color.red.opacity(0.85))
                }
                .buttonStyle(.plain)
            }

            settingsCard {
                ForEach(Array(shortcuts.enumerated()), id: \.offset) { idx, pair in
                    if idx > 0 {
                        Divider().overlay(store.theme.border.opacity(0.5))
                    }
                    HStack {
                        Text(pair.1)
                            .font(.callout)
                            .foregroundStyle(store.theme.textPrimary)
                        Spacer()
                        Text(pair.0)
                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                            .foregroundStyle(store.theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(store.theme.background)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func header(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(store.theme.textPrimary)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(store.theme.textSecondary)
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(14)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.theme.border, lineWidth: 1))
    }

    private func settingRow<Control: View>(
        _ title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(store.theme.textPrimary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(store.theme.textSecondary)
            }
            Spacer()
            control()
        }
    }
}

struct SettingsPillButtonStyle: ButtonStyle {
    let theme: DiverTheme
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(active ? .semibold : .regular))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(active ? theme.accent : theme.background)
            .foregroundStyle(active ? theme.accentForeground : theme.textPrimary)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(active ? theme.accent : theme.border, lineWidth: 1))
    }
}
