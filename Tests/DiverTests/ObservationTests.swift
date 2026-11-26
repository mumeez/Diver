import Foundation
import Combine
import Testing
@testable import DiverCore

/// Regression coverage for BrowserSession forwarding DirectoryStore's
/// objectWillChange, and for hidden-file enumeration in DirectoryStore.
@MainActor
struct ObservationTests {
    /// Records publishes without capturing a mutable local in a Combine closure.
    private final class PublishCounter: @unchecked Sendable {
        private(set) var count = 0
        func record() { count += 1 }
    }

    private func makeSandbox() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-observation-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data("visible".utf8).write(to: url.appendingPathComponent("visible.txt"))
        try Data("secret".utf8).write(to: url.appendingPathComponent(".secret"))
        return url
    }

    /// DirectoryStore kicks off a load in init and again from property observers;
    /// wait until the newest generation has applied before making assertions.
    private func waitFor(_ predicate: @MainActor () -> Bool) async {
        for _ in 0..<200 {
            if predicate() { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    private func waitForSettledLoad(in store: DirectoryStore) async {
        await waitFor { !store.isLoading && !store.items.isEmpty }
    }

    @Test func hiddenFilesAreExcludedByDefault() async throws {
        let dir = try makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }

        let session = BrowserSession(url: dir)
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        let names = Set(session.store.items.map(\.name))
        #expect(!names.contains(".secret"))
        #expect(names.contains("visible.txt"))
    }

    @Test func enablingShowHiddenPublishesThroughSessionAndRevealsHiddenFiles() async throws {
        let dir = try makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }

        let session = BrowserSession(url: dir)
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        let counter = PublishCounter()
        let cancellable = session.objectWillChange.sink { _ in
            MainActor.assumeIsolated { counter.record() }
        }

        session.store.showHidden = true
        await session.store.load()
        await waitFor { Set(session.store.items.map(\.name)).contains(".secret") }

        let names = Set(session.store.items.map(\.name))
        #expect(counter.count >= 1)
        #expect(names.contains(".secret"))
        #expect(names.contains("visible.txt"))
        withExtendedLifetime(cancellable) {}
    }

    @Test func mutatingStoreFilterPublishesThroughSession() async throws {
        let dir = try makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }

        let session = BrowserSession(url: dir)
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        let counter = PublishCounter()
        let cancellable = session.objectWillChange.sink { _ in
            MainActor.assumeIsolated { counter.record() }
        }

        session.store.filter = "visible"
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        #expect(counter.count >= 1)
        withExtendedLifetime(cancellable) {}
    }

    @Test func refreshingStorePublishesThroughSession() async throws {
        let dir = try makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }

        let session = BrowserSession(url: dir)
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        let counter = PublishCounter()
        let cancellable = session.objectWillChange.sink { _ in
            MainActor.assumeIsolated { counter.record() }
        }

        session.store.refresh()
        await session.store.load()
        await waitForSettledLoad(in: session.store)

        #expect(counter.count >= 1)
        withExtendedLifetime(cancellable) {}
    }
}
