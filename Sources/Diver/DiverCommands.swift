import SwiftUI
import DiverCore

struct DiverCommands: Commands {
    @ObservedObject var workspace: WorkspaceController

    var body: some Commands {
        CommandMenu("Navigate") {
            Button("Back") { workspace.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            Button("Forward") { workspace.goForward() }
                .keyboardShortcut("]", modifiers: .command)
            Button("Enclosing Folder") { workspace.goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
            Button("Home") { workspace.goHome() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Location Bar") { workspace.focus(.location) }
                .keyboardShortcut("l", modifiers: .command)
            Button("Go to Folder") { workspace.focus(.location) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            Button("Filter This Folder") { workspace.focus(.filter) }
                .keyboardShortcut("f", modifiers: .command)
        }

        CommandMenu("View") {
            Button("Icon View") { workspace.setViewMode(.grid) }
                .keyboardShortcut("1", modifiers: .command)
            Button("List View") { workspace.setViewMode(.list) }
                .keyboardShortcut("2", modifiers: .command)
            Toggle("Show Hidden Files", isOn: Binding(
                get: { workspace.showHidden },
                set: { value in
                    if value != workspace.showHidden { workspace.toggleHidden() }
                }
            ))
                .keyboardShortcut(".", modifiers: [.command, .shift])
            Button("Refresh") { workspace.refresh() }
                .keyboardShortcut("r", modifiers: .command)
            Button("Toggle Split View") { workspace.toggleSplit() }
                .keyboardShortcut("s", modifiers: [.command, .option])
            Button("Focus Left Pane") { workspace.cyclePane(-1) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Button("Focus Right Pane") { workspace.cyclePane(1) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
        }

        CommandMenu("File") {
            Button("New Folder") { workspace.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Rename") { workspace.renameSelected() }
                .keyboardShortcut("r", modifiers: [.command, .option])
                .disabled(workspace.isTextFieldFocused)
            Button("Duplicate") { workspace.duplicateSelection() }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
            Button("Move to Trash") { workspace.trashSelection() }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
            Button("Quick Look") { workspace.quickLook() }
                .disabled(workspace.isTextFieldFocused)
            Button("Select All") { workspace.selectAll() }
                .keyboardShortcut("a", modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
            Button("Copy") { workspace.copySelection() }
                .keyboardShortcut("c", modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
            Button("Cut") { workspace.copySelection(cut: true) }
                .keyboardShortcut("x", modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
            Button("Paste") { workspace.paste() }
                .keyboardShortcut("v", modifiers: .command)
                .disabled(workspace.isTextFieldFocused)
        }
    }
}
