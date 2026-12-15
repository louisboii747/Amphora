import Foundation
import Testing
@testable import Amphora

struct WineRuntimeDetectorTests {
    @Test func rejectsNonFileURL() async throws {
        let detector = WineRuntimeDetector(runner: unusedRunner)
        await #expect(throws: WineRuntimeError.notFileURL) {
            try await detector.validate(URL(string: "https://example.com/wine")!)
        }
    }

    @Test func rejectsMissingFile() async throws {
        let detector = WineRuntimeDetector(runner: unusedRunner)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        await #expect(throws: WineRuntimeError.fileUnavailable) {
            try await detector.validate(url)
        }
    }

    @Test func rejectsDirectory() async throws {
        let detector = WineRuntimeDetector(runner: unusedRunner)
        await #expect(throws: WineRuntimeError.notRegularFile) {
            try await detector.validate(FileManager.default.temporaryDirectory)
        }
    }

    @Test func rejectsFileWithoutExecutePermission() async throws {
        try await withExecutable(permissions: 0o644) { url in
            let detector = WineRuntimeDetector(runner: unusedRunner)
            await #expect(throws: WineRuntimeError.notExecutable) {
                try await detector.validate(url)
            }
        }
    }

    @Test(arguments: ["wine-10.0", "wine-9.0 (Staging)", "wine-10.0-123-gabc", "wine-10.0 (CrossOver test)"])
    func acceptsReportedVersions(version: String) async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { executable, arguments, timeout in
                #expect(executable == url)
                #expect(arguments == ["--version"])
                #expect(timeout == .seconds(5))
                return output(stdout: "\(version)\n")
            })
            let result = try await detector.validate(url)
            #expect(result.executableURL == url)
            #expect(result.reportedVersion == version)
        }
    }

    @Test func acceptsVersionOnStandardError() async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in
                output(stderr: "wine-10.0\n")
            })
            let result = try await detector.validate(url)
            #expect(result.reportedVersion == "wine-10.0")
        }
    }

    @Test func rejectsUnsuccessfulExitEvenWithVersionOutput() async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in
                output(stdout: "wine-10.0", stderr: "missing library", exitCode: 1)
            })
            await #expect(throws: WineRuntimeError.unsuccessfulExit(
                code: 1, wasSignalled: false, diagnostics: "missing library\nwine-10.0"
            )) {
                try await detector.validate(url)
            }
        }
    }

    @Test func preservesLoaderFailureEvenWithVersionOutput() async throws {
        let diagnostic = "dyld: Library not loaded: @rpath/libwine.dylib"
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in
                ProcessOutput(standardOutput: "wine-11.0", standardError: diagnostic, exitCode: 6, wasSignalled: true)
            })
            await #expect(throws: WineRuntimeError.unsuccessfulExit(
                code: 6, wasSignalled: true, diagnostics: diagnostic + "\nwine-11.0"
            )) {
                try await detector.validate(url)
            }
        }
    }

    @Test func rejectsSignalTermination() async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in
                ProcessOutput(standardOutput: "", standardError: "", exitCode: 9, wasSignalled: true)
            })
            await #expect(throws: WineRuntimeError.unsuccessfulExit(code: 9, wasSignalled: true, diagnostics: "")) {
                try await detector.validate(url)
            }
        }
    }

    @Test(arguments: ["", "another-tool 1.0", "wine-development", "wine-", "wine-10.0 " + String(repeating: "x", count: 300)])
    func rejectsUnrecognizedOutput(text: String) async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in output(stdout: text) })
            await #expect(throws: WineRuntimeError.unrecognizedVersion(text)) {
                try await detector.validate(url)
            }
        }
    }

    @Test(arguments: [ProcessExecutionError.launchDenied("operation not permitted"), .launchFailed("bad executable"), .timedOut, .outputLimitExceeded])
    func preservesProcessErrors(error: ProcessExecutionError) async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in throw error })
            await #expect(throws: WineRuntimeError.process(error)) {
                try await detector.validate(url)
            }
        }
    }

    @Test func preservesCancellation() async throws {
        try await withExecutable { url in
            let detector = WineRuntimeDetector(runner: StubRunner { _, _, _ in throw CancellationError() })
            await #expect(throws: CancellationError.self) {
                try await detector.validate(url)
            }
        }
    }

    private var unusedRunner: StubRunner {
        StubRunner { _, _, _ in
            Issue.record("Invalid files must not reach the process runner")
            return output()
        }
    }
}

private struct StubRunner: ProcessRunning {
    let action: @Sendable (URL, [String], Duration) async throws -> ProcessOutput

    func run(executableURL: URL, arguments: [String], timeout: Duration) async throws -> ProcessOutput {
        try await action(executableURL, arguments, timeout)
    }
}

private func output(stdout: String = "", stderr: String = "", exitCode: Int32 = 0) -> ProcessOutput {
    ProcessOutput(standardOutput: stdout, standardError: stderr, exitCode: exitCode, wasSignalled: false)
}

private func withExecutable(
    permissions: Int = 0o755, action: (URL) async throws -> Void
) async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("wine fixture ; $(not-a-command)")
    try Data("test fixture".utf8).write(to: url)
    try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
    try await action(url)
}
