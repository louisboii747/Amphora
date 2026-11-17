import Darwin
import Foundation

struct FoundationProcessRunner: ProcessRunning {
    func run(executableURL: URL, arguments: [String], timeout: Duration) async throws -> ProcessOutput {
        let cancellation = ProcessCancellation()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            let output = try await Task.detached(priority: .utility) {
                try execute(executableURL: executableURL, arguments: arguments, timeout: timeout, cancellation: cancellation)
            }.value
            try Task.checkCancellation()
            return output
        } onCancel: {
            cancellation.cancel()
        }
    }

    private func execute(
        executableURL: URL, arguments: [String], timeout: Duration, cancellation: ProcessCancellation
    ) throws -> ProcessOutput {
        let process = Process()
        let stdout = Pipe()
        let stderr = Pipe()
        defer {
            try? stdout.fileHandleForReading.close()
            try? stdout.fileHandleForWriting.close()
            try? stderr.fileHandleForReading.close()
            try? stderr.fileHandleForWriting.close()
        }
        try makeNonblocking(stdout.fileHandleForReading.fileDescriptor)
        try makeNonblocking(stderr.fileHandleForReading.fileDescriptor)
        process.executableURL = executableURL
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = stdout
        process.standardError = stderr
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        try cancellation.check()
        do {
            try process.run()
        } catch {
            let error = error as NSError
            let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError
            let details = [error, underlying].compactMap { $0 }.map {
                "\($0.domain) \($0.code): \($0.localizedDescription)"
            }.joined(separator: " ")
            let denied = [error, underlying].compactMap { $0 }.contains {
                ($0.domain == NSPOSIXErrorDomain && [Int(EACCES), Int(EPERM)].contains($0.code))
                    || ($0.domain == NSCocoaErrorDomain && $0.code == NSFileReadNoPermissionError)
            }
            throw denied ? ProcessExecutionError.launchDenied(details) : ProcessExecutionError.launchFailed(details)
        }
        try? stdout.fileHandleForWriting.close()
        try? stderr.fileHandleForWriting.close()
        var output = Data()
        var errors = Data()
        do {
            while process.isRunning {
                try cancellation.check()
                guard clock.now < deadline else { throw ProcessExecutionError.timedOut }
                try drain(stdout.fileHandleForReading.fileDescriptor, into: &output)
                try drain(stderr.fileHandleForReading.fileDescriptor, into: &errors)
                Thread.sleep(forTimeInterval: 0.01)
            }
            try cancellation.check()
            try drain(stdout.fileHandleForReading.fileDescriptor, into: &output)
            try drain(stderr.fileHandleForReading.fileDescriptor, into: &errors)
        } catch {
            try stop(process)
            throw error
        }
        return ProcessOutput(
            standardOutput: String(decoding: output, as: UTF8.self),
            standardError: String(decoding: errors, as: UTF8.self),
            exitCode: process.terminationStatus,
            wasSignalled: process.terminationReason == .uncaughtSignal
        )
    }

    private func makeNonblocking(_ descriptor: Int32) throws {
        let flags = fcntl(descriptor, F_GETFL)
        guard flags >= 0, fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) >= 0 else {
            throw ProcessExecutionError.outputReadFailed(errno)
        }
    }

    private func drain(_ descriptor: Int32, into data: inout Data) throws {
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count == 0 { return }
            if count < 0 {
                if errno == EINTR { continue }
                if errno == EAGAIN || errno == EWOULDBLOCK { return }
                throw ProcessExecutionError.outputReadFailed(errno)
            }
            guard data.count + count <= 65_536 else { throw ProcessExecutionError.outputLimitExceeded }
            data.append(contentsOf: buffer.prefix(count))
        }
    }

    private func stop(_ process: Process) throws {
        guard process.isRunning else { return }
        process.terminate()
        let clock = ContinuousClock()
        let grace = clock.now + .milliseconds(250)
        while process.isRunning && clock.now < grace {
            Thread.sleep(forTimeInterval: 0.01)
        }
        if process.isRunning {
            guard Darwin.kill(process.processIdentifier, SIGKILL) == 0 || errno == ESRCH else {
                throw ProcessExecutionError.terminationFailed
            }
            let deadline = clock.now + .seconds(1)
            while process.isRunning && clock.now < deadline {
                Thread.sleep(forTimeInterval: 0.01)
            }
        }
        guard !process.isRunning else { throw ProcessExecutionError.terminationFailed }
    }
}

private final class ProcessCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var isCancelled = false

    func cancel() {
        lock.withLock { isCancelled = true }
    }

    func check() throws {
        if lock.withLock({ isCancelled }) {
            throw CancellationError()
        }
    }
}
