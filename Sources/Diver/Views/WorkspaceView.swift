import SwiftUI
import DiverCore

enum DiverViewMode: String {
    case grid
    case list
}

struct WorkspaceView: View {
    @Environment(\.diverTheme) private var theme
    @EnvironmentObject private var workspace: WorkspaceController
    @EnvironmentObject private var operations: FileOperations

    @FocusState private var focusedField: WorkspaceField?
    @State private var toast: String?
    @State private var toastID = UUID()

    private var activeSession: BrowserSession { workspace.activeSession }
    private var activeSelection: Set<URL> { workspace.activeSelection }

    var body: some View {
        NavigationSplitView {
            SidebarView { place in
                workspace.navigate(to: place.url)
            }
        } detail: {
            VStack(spacing: 0) {
                toolbar
                paneArea
                StatusBarView(store: activeSession.store, selection: activeSelection)
            }
            .background(Color(hex: theme.tokens.bg))
        }
        .onChange(of: operations.message) { _, newValue in
            guard let newValue else { return }
            toast = newValue
            toastID = UUID()
        }
        .onChange(of: toastID) { _, _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                toast = nil
            }
        }
        .onChange(of: workspace.focusRequest) { _, request in
            guard let request else { return }
            focusedField = request
            workspace.focusRequest = nil
        }
        .onChange(of: focusedField) { _, field in
            workspace.isTextFieldFocused = field != nil
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .id(toastID)
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: toast)
    }

    private var toolbar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Button { workspace.goBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!activeSession.canGoBack)
                .help("Back (Cmd+[)")

                Button { workspace.goForward() } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!activeSession.canGoForward)
                .help("Forward (Cmd+])")

                Button { workspace.goUp() } label: {
                    Image(systemName: "arrow.up")
                }
                .help("Enclosing folder (Cmd+Up)")

                Breadcrumbs(url: activeSession.store.url) { url in
                    workspace.navigate(to: url)
                }
                .frame(maxWidth: .infinity)

                Button { workspace.quickLook() } label: {
                    Image(systemName: "eye")
                }
                .disabled(activeSelection.isEmpty)
                .help("Quick Look selected files (Space)")

                Picker("View", selection: Binding(
                    get: { workspace.viewMode },
                    set: { workspace.setViewMode($0) }
                )) {
                    Image(systemName: "square.grid.2x2").tag(DiverViewMode.grid)
                    Image(systemName: "list.bullet").tag(DiverViewMode.list)
                }
                .pickerStyle(.segmented)
                .frame(width: 96)

                Button {
                    withAnimation { workspace.toggleSplit() }
                } label: {
                    Image(systemName: workspace.split
                          ? "rectangle.split.2x1.fill"
                          : "rectangle.split.2x1")
                }
                .help("Toggle split view (Cmd+Option+S)")

                ThemeSwitcher()
            }

            HStack(spacing: 8) {
                TextField("Go to folder (Cmd+L)", text: Binding(
                    get: { workspace.locationText },
                    set: { workspace.locationText = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .location)
                .onSubmit {
                    let candidate = resolvedURL(from: workspace.locationText)
                    var isDirectory: ObjCBool = false
                    if FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDirectory),
                       isDirectory.boolValue {
                        workspace.navigate(to: candidate)
                        workspace.locationText = ""
                    } else {
                        operations.message = "Folder not found: \(workspace.locationText)"
                    }
                }

                TextField("Filter this folder (Cmd+F)", text: Binding(
                    get: { activeSession.store.filter },
                    set: { activeSession.store.filter = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
                .focused($focusedField, equals: .filter)

                Toggle("Hidden", isOn: Binding(
                    get: { workspace.showHidden },
                    set: { workspace.setHidden($0) }
                ))
                .toggleStyle(.checkbox)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(hex: theme.tokens.bgElevated))
    }

    private var paneArea: some View {
        HStack(spacing: 0) {
            BrowserPane(
                session: workspace.left,
                selection: Binding(
                    get: { workspace.leftSelection },
                    set: { workspace.leftSelection = $0 }
                ),
                viewMode: workspace.viewMode,
                isFocused: !workspace.focusRight || !workspace.split,
                focus: { workspace.cyclePane(-1) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if workspace.split {
                Rectangle()
                    .fill(Color(hex: theme.tokens.border))
                    .frame(width: 1)

                BrowserPane(
                    session: workspace.right,
                    selection: Binding(
                        get: { workspace.rightSelection },
                        set: { workspace.rightSelection = $0 }
                    ),
                    viewMode: workspace.viewMode,
                    isFocused: workspace.focusRight,
                    focus: { workspace.cyclePane(1) }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onKeyPress { press in
            guard !workspace.isTextFieldFocused else { return .ignored }
            if press.key == .space {
                workspace.quickLook()
                return .handled
            }
            if press.key == .return {
                workspace.renameSelected()
                return .handled
            }
            return .ignored
        }
    }

    private func resolvedURL(from input: String) -> URL {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if trimmed == "~" { return URL(fileURLWithPath: home) }
        if trimmed.hasPrefix("~/") { return URL(fileURLWithPath: home + String(trimmed.dropFirst(1))) }
        if trimmed.hasPrefix("/") { return URL(fileURLWithPath: trimmed) }
        return activeSession.store.url.appendingPathComponent(trimmed)
    }
}
