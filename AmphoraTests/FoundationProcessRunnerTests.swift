import Darwin
import Foundation
import Security
import Testing
@testable import Amphora

struct FoundationProcessRunnerTests {
    private let runner = FoundationProcessRunner()

    @Test func hostKeepsSandboxAndScopedRuntimeAccess() throws {
        let task = try #require(SecTaskCreateFromSelf(nil))
        let key = "com.apple.security.temporary-exception.files.home-relative-path"
        func entitlement(_ name: String) -> Any? {
            SecTaskCopyValueForEntitlement(task, name as CFString, nil)
        }
        #expect(entitlement("com.apple.security.app-sandbox") as? Bool == true)
        #expect(entitlement(key + ".read-only") as? [String] == [
            "/Library/Application Support/io.github.louisboii747.Amphora/Runtimes/"
        ])
        #expect(entitlement(key + ".read-write") == nil)
    }

    @Test func passesArgumentsLiterally() async throws {
        let literal = "a path with spaces ; $(not-a-command) ' quoted"
        let result = try await runner.run(
            executableURL: URL(fileURLWithPath: "/usr/bin/printf"), arguments: ["%s", literal], timeout: .seconds(2)
        )
        #expect(result.standardOutput == literal)
        #expect(result.standardError.isEmpty)
        #expect(result.exitCode == 0)
        #expect(!result.wasSignalled)
    }

    @Test func capturesBothStreamsAndExitStatus() async throws {
        let result = try await runner.run(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "printf 'out'; printf 'err' >&2; exit 7"], timeout: .seconds(2)
        )
        #expect(result.standardOutput == "out")
        #expect(result.standardError == "err")
        #expect(result.exitCode == 7)
    }

    @Test func reportsLaunchFailure() async throws {
        do {
            _ = try await runner.run(
                executableURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                arguments: [], timeout: .seconds(1)
            )
            Issue.record("A missing executable must not launch")
        } catch let error as ProcessExecutionError {
            guard case .launchFailed = error else {
                Issue.record("Expected a launch failure, received \(error)")
                return
            }
        }
    }

    @Test func boundsOutputAndStopsProducer() async throws {
        await #expect(throws: ProcessExecutionError.outputLimitExceeded) {
            try await runner.run(
                executableURL: URL(fileURLWithPath: "/usr/bin/yes"), arguments: [], timeout: .seconds(2)
            )
        }
    }

    @Test func timeoutKillsProcessThatIgnoresTermination() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pidFile = directory.appendingPathComponent("pid")
        let start = ContinuousClock.now
        await #expect(throws: ProcessExecutionError.timedOut) {
            try await runner.run(
                executableURL: URL(fileURLWithPath: "/bin/sh"),
                arguments: ["-c", "trap '' TERM; printf '%d' $$ > \"$1\"; while :; do :; done", "probe", pidFile.path],
                timeout: .milliseconds(300)
            )
        }
        #expect(start.duration(to: .now) < .seconds(2))
        let pid = try #require(Int32(String(contentsOf: pidFile, encoding: .utf8)))
        #expect(Darwin.kill(pid, 0) == -1)
        #expect(errno == ESRCH)
    }

    @Test func cancellationStopsRunningProcess() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pidFile = directory.appendingPathComponent("pid")
        let task = Task {
            try await runner.run(
                executableURL: URL(fileURLWithPath: "/bin/sh"),
                arguments: ["-c", "printf '%d' $$ > \"$1\"; exec /bin/sleep 60", "probe", pidFile.path],
                timeout: .seconds(5)
            )
        }
        let deadline = ContinuousClock.now + .seconds(2)
        while !FileManager.default.fileExists(atPath: pidFile.path), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        let pid = try #require(Int32(String(contentsOf: pidFile, encoding: .utf8)))
        #expect(Darwin.kill(pid, 0) == -1)
        #expect(errno == ESRCH)
    }

    @Test func doesNotWaitForInheritedPipeToClose() async throws {
        let start = ContinuousClock.now
        let result = try await runner.run(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "/bin/sleep 1 & printf 'done'"], timeout: .seconds(2)
        )
        #expect(result.standardOutput == "done")
        #expect(start.duration(to: .now) < .milliseconds(900))
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
