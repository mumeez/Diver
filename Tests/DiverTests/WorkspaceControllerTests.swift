import Foundation
import Combine
import Testing
@testable import Diver
@testable import DiverCore

/// Regression coverage for WorkspaceController owning the hidden-file toggle
/// and applying it to both panes.
@MainActor
struct WorkspaceControllerTests {
    private final class PublishCounter: @unchecked Sendable {
        private(set) var count = 0
        func record() { count += 1 }
    }

    @Test func toggleHiddenFlipsStateAndPublishesWithoutChangingSplit() {
        let workspace = WorkspaceController()
        let counter = PublishCounter()
        let cancellable = workspace.objectWillChange.sink { _ in
            MainActor.assumeIsolated { counter.record() }
        }
        let splitBefore = workspace.split

        workspace.toggleHidden()

        #expect(workspace.showHidden == true)
        #expect(counter.count >= 1)
        #expect(workspace.split == splitBefore)
        withExtendedLifetime(cancellable) {}
    }

    @Test func toggleHiddenTwiceReturnsToHiddenFilesOff() {
        let workspace = WorkspaceController()

        workspace.toggleHidden()
        workspace.toggleHidden()

        #expect(workspace.showHidden == false)
    }

    @Test func setHiddenTrueEnablesHiddenFilesInBothPanes() {
        let workspace = WorkspaceController()

        workspace.setHidden(true)

        #expect(workspace.left.store.showHidden == true)
        #expect(workspace.right.store.showHidden == true)
    }

    @Test func setHiddenFalseDisablesHiddenFilesInBothPanes() {
        let workspace = WorkspaceController()
        workspace.setHidden(true)

        workspace.setHidden(false)

        #expect(workspace.left.store.showHidden == false)
        #expect(workspace.right.store.showHidden == false)
    }

    @Test func setHiddenPublishesControllerChange() {
        let workspace = WorkspaceController()
        let counter = PublishCounter()
        let cancellable = workspace.objectWillChange.sink { _ in
            MainActor.assumeIsolated { counter.record() }
        }

        workspace.setHidden(true)

        #expect(counter.count >= 1)
        withExtendedLifetime(cancellable) {}
    }
}
