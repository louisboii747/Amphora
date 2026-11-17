import Foundation

struct WineRuntimeValidation: Equatable, Sendable {
    let executableURL: URL
    let reportedVersion: String
}

enum WineRuntimeError: Error, Equatable, Sendable {
    case notFileURL
    case fileUnavailable
    case notRegularFile
    case notExecutable
    case process(ProcessExecutionError)
    case unsuccessfulExit(code: Int32, wasSignalled: Bool, diagnostics: String)
    case unrecognizedVersion(String)
}

actor WineRuntimeDetector {
    private let runner: any ProcessRunning

    init(runner: any ProcessRunning = FoundationProcessRunner()) {
        self.runner = runner
    }

    func validate(_ executableURL: URL) async throws -> WineRuntimeValidation {
        try Task.checkCancellation()
        guard executableURL.isFileURL else { throw WineRuntimeError.notFileURL }
        let accessed = executableURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { executableURL.stopAccessingSecurityScopedResource() }
        }
        let url = executableURL.standardizedFileURL
        let resolved = url.resolvingSymlinksInPath()
        guard let values = try? resolved.resourceValues(forKeys: [.isRegularFileKey]) else {
            throw WineRuntimeError.fileUnavailable
        }
        guard values.isRegularFile == true else { throw WineRuntimeError.notRegularFile }
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: resolved.path),
              let permissions = attributes[.posixPermissions] as? NSNumber else {
            throw WineRuntimeError.fileUnavailable
        }
        guard permissions.intValue & 0o111 != 0 else {
            throw WineRuntimeError.notExecutable
        }
        let output: ProcessOutput
        do {
            output = try await runner.run(executableURL: url, arguments: ["--version"], timeout: .seconds(5))
        } catch let error as ProcessExecutionError {
            throw WineRuntimeError.process(error)
        }
        try Task.checkCancellation()
        guard output.exitCode == 0, !output.wasSignalled else {
            throw WineRuntimeError.unsuccessfulExit(
                code: output.exitCode, wasSignalled: output.wasSignalled,
                diagnostics: diagnostics(output)
            )
        }
        let lines = [output.standardOutput, output.standardError].flatMap {
            $0.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        }
        guard let version = lines.first(where: {
            $0.utf8.count <= 256 && $0.wholeMatch(of: #/wine-[0-9]+(?:\.[0-9]+)*[^\r\n]*/#) != nil
        }) else {
            throw WineRuntimeError.unrecognizedVersion(diagnostics(output))
        }
        return WineRuntimeValidation(executableURL: url, reportedVersion: version)
    }

    private func diagnostics(_ output: ProcessOutput) -> String {
        String([output.standardError, output.standardOutput]
            .filter { !$0.isEmpty }.joined(separator: "\n").prefix(2048))
    }
}
