import Foundation

struct ProcessOutput: Equatable, Sendable {
    let standardOutput: String
    let standardError: String
    let exitCode: Int32
    let wasSignalled: Bool
}

enum ProcessExecutionError: Error, Equatable, Sendable {
    case launchDenied(String)
    case launchFailed(String)
    case timedOut
    case outputLimitExceeded
    case outputReadFailed(Int32)
    case terminationFailed
}

protocol ProcessRunning: Sendable {
    func run(executableURL: URL, arguments: [String], timeout: Duration) async throws -> ProcessOutput
}
