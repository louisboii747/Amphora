import Foundation
import Testing
@testable import Amphora

@MainActor
struct WineRuntimeSelectionTests {
    @Test func startsWithoutRuntime() {
        let selection = WineRuntimeSelection { url in validation(url) }
        #expect(selection.executableURL == nil)
        #expect(selection.status == .notSelected)
    }

    @Test func publishesValidationResult() async throws {
        let url = URL(fileURLWithPath: "/test/wine")
        let selection = WineRuntimeSelection { url in validation(url) }
        selection.select(url)
        #expect(selection.status == .checking)
        try await waitUntil { !selection.isChecking }
        #expect(selection.status == .checked(validation(url)))
    }

    @Test func publishesStructuredFailure() async throws {
        let selection = WineRuntimeSelection { _ in throw WineRuntimeError.fileUnavailable }
        selection.select(URL(fileURLWithPath: "/missing/wine"))
        try await waitUntil { !selection.isChecking }
        #expect(selection.status == .failed(.fileUnavailable))
    }

    @Test func cancellationWaitsForValidationToStop() async throws {
        let selection = WineRuntimeSelection { url in
            try await Task.sleep(for: .seconds(10))
            return validation(url)
        }
        selection.select(URL(fileURLWithPath: "/test/wine"))
        selection.cancel()
        #expect(selection.status == .cancelling)
        try await waitUntil { !selection.isChecking }
        #expect(selection.status == .cancelled)
    }

    @Test func replacementCannotPublishStaleResult() async throws {
        let old = URL(fileURLWithPath: "/old/wine")
        let new = URL(fileURLWithPath: "/new/wine")
        let gate = ValidationGate()
        let selection = WineRuntimeSelection { url in
            if url == old { await gate.wait() }
            if url == new { #expect(await gate.wasReleased) }
            return validation(url)
        }
        selection.select(old)
        try await waitUntil { await gate.isWaiting }
        selection.select(new)
        #expect(selection.isChecking)
        await gate.release()
        try await waitUntil { !selection.isChecking }
        #expect(selection.executableURL == new)
        #expect(selection.status == .checked(validation(new)))
    }

    @Test func shutdownWaitsForProbeCancellation() async throws {
        let selection = WineRuntimeSelection { url in
            try await Task.sleep(for: .seconds(10))
            return validation(url)
        }
        selection.select(URL(fileURLWithPath: "/test/wine"))
        await selection.cancelAndWait()
        #expect(selection.status == .cancelled)
        #expect(!selection.isChecking)
    }

    private func waitUntil(_ predicate: () async -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while !(await predicate()), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(await predicate())
    }
}

private func validation(_ url: URL) -> WineRuntimeValidation {
    WineRuntimeValidation(executableURL: url, reportedVersion: "wine-0.0 (test)")
}

private actor ValidationGate {
    private var continuation: CheckedContinuation<Void, Never>?
    var isWaiting: Bool { continuation != nil }
    private(set) var wasReleased = false

    func wait() async {
        await withCheckedContinuation { continuation = $0 }
    }

    func release() {
        wasReleased = true
        continuation?.resume()
        continuation = nil
    }
}
