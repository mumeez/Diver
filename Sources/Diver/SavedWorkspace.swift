import AppKit
import SwiftUI

struct SavedWorkspace: Codable {
    indirect enum Tree: Codable {
        case folder(URL, String, CGFloat, Bool)
        case split(Bool, CGFloat, Tree, Tree)

        init(_ node: TileNode, focus: UUID) {
            switch node {
            case .leaf(let pane):
                self = .folder(pane.currentURL, pane.viewMode.rawValue, pane.scrollWidth, pane.id == focus)
            case let .split(_, axis, ratio, first, second):
                self = .split(axis == .horizontal, ratio, Tree(first, focus: focus), Tree(second, focus: focus))
            }
        }

        func build(focus: inout UUID?, make: (URL) -> PaneState) -> TileNode {
            switch self {
            case let .folder(url, mode, width, active):
                let pane = make(url)
                pane.viewMode = ViewMode(rawValue: mode) ?? .grid
                pane.scrollWidth = width
                if active { focus = pane.id }
                return .leaf(pane)
            case let .split(horizontal, ratio, first, second):
                return .split(id: UUID(), axis: horizontal ? .horizontal : .vertical, ratio: ratio,
                              first: first.build(focus: &focus, make: make),
                              second: second.build(focus: &focus, make: make))
            }
        }
    }

    let name: String
    let layout: String
    let tree: Tree
}

struct WorkspaceMenu: View {
    let store: DiverStore
    @AppStorage("diver.namedLayouts.v1") private var archive = Data()

    private var entries: [SavedWorkspace] {
        (try? JSONDecoder().decode([SavedWorkspace].self, from: archive)) ?? []
    }

    var body: some View {
        Button("Save Workspace…") { save() }
        if !entries.isEmpty {
            Divider()
            ForEach(entries, id: \.name) { item in
                Button(item.name) { store.restoreWorkspace(item) }
            }
            Menu("Forget Workspace") {
                ForEach(entries, id: \.name) { item in
                    Button(item.name) {
                        let alert = NSAlert()
                        alert.messageText = "Forget “\(item.name)”?"
                        alert.informativeText = "Only the saved layout will be removed. Your files stay in place."
                        alert.addButton(withTitle: "Cancel")
                        alert.addButton(withTitle: "Forget")
                        if alert.runModal() == .alertSecondButtonReturn {
                            persist(entries.filter { $0.name != item.name })
                        }
                    }
                }
            }
        }
    }

    private func persist(_ workspaces: [SavedWorkspace]) {
        do { archive = try JSONEncoder().encode(workspaces) }
        catch { store.showToast(error.localizedDescription, isError: true) }
    }

    private func save() {
        let prompt = NSAlert()
        prompt.messageText = "Save this workspace"
        prompt.informativeText = "Keep the folders, split sizes, view modes and active pane on this Mac."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = "Workspace name"
        prompt.accessoryView = field
        prompt.window.initialFirstResponder = field
        prompt.addButton(withTitle: "Save")
        prompt.addButton(withTitle: "Cancel")
        guard prompt.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { store.showToast("Enter a workspace name", isError: true); return }
        if entries.contains(where: { $0.name == name }) {
            let confirm = NSAlert()
            confirm.messageText = "Replace the saved layout for “\(name)”?"
            confirm.addButton(withTitle: "Cancel")
            confirm.addButton(withTitle: "Replace")
            guard confirm.runModal() == .alertSecondButtonReturn else { return }
        }
        let item = SavedWorkspace(name: name, layout: store.layoutMode.rawValue,
                                  tree: .init(store.root, focus: store.focusedPaneID))
        persist([item] + entries.filter { $0.name != name })
    }
}
