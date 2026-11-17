import Foundation
import Observation

@MainActor
@Observable
final class WineRuntimeSelection {
    enum Status: Equatable {
        case notSelected
        case checking
        case cancelling
        case checked(WineRuntimeValidation)
        case failed(WineRuntimeError)
        case cancelled
    }

    private(set) var executableURL: URL?
    private(set) var status: Status = .notSelected
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var requestID = UUID()
    private let validate: @Sendable (URL) async throws -> WineRuntimeValidation

    var isChecking: Bool {
        status == .checking || status == .cancelling
    }

    init(validate: @escaping @Sendable (URL) async throws -> WineRuntimeValidation) {
        self.validate = validate
    }

    func select(_ url: URL) {
        let previous = task
        previous?.cancel()
        let id = UUID()
        requestID = id
        executableURL = url
        status = .checking
        let validate = validate
        task = Task { [weak self] in
            await previous?.value
            do {
                try Task.checkCancellation()
                let result = try await validate(url)
                try Task.checkCancellation()
                guard let self, requestID == id else { return }
                status = .checked(result)
                task = nil
            } catch {
                guard let self, requestID == id else { return }
                if error is CancellationError {
                    status = .cancelled
                } else {
                    status = .failed(error as? WineRuntimeError ?? .process(.launchFailed(error.localizedDescription)))
                }
                task = nil
            }
        }
    }

    func cancel() {
        guard status == .checking else { return }
        status = .cancelling
        task?.cancel()
    }

    func cancelAndWait() async {
        guard let task else { return }
        cancel()
        await task.value
    }
}
