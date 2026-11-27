import Combine
import Foundation

extension Publisher where Failure == Never {
    func firstValue() async -> Output {
        await withCheckedContinuation { continuation in
            let gate = FirstValueGate<Output>()
            gate.cancellable = sink { value in
                gate.resume(continuation, returning: value)
            }
        }
    }
}

extension Publisher where Failure == Error {
    func firstValue() async throws -> Output {
        try await withCheckedThrowingContinuation { continuation in
            let gate = FirstValueGate<Output>()
            gate.cancellable = sink { completion in
                if case .failure(let error) = completion {
                    gate.resume(continuation, throwing: error)
                }
            } receiveValue: { value in
                gate.resume(continuation, returning: value)
            }
        }
    }
}

private final class FirstValueGate<Output>: @unchecked Sendable {
    var cancellable: AnyCancellable?
    private var resumed = false
    private let lock = NSLock()

    func resume(_ continuation: CheckedContinuation<Output, Never>, returning value: Output) {
        lock.lock()
        let shouldResume = !resumed
        resumed = true
        lock.unlock()
        guard shouldResume else { return }
        continuation.resume(returning: value)
    }

    func resume(_ continuation: CheckedContinuation<Output, Error>, returning value: Output) {
        lock.lock()
        let shouldResume = !resumed
        resumed = true
        lock.unlock()
        guard shouldResume else { return }
        continuation.resume(returning: value)
    }

    func resume(_ continuation: CheckedContinuation<Output, Error>, throwing error: Error) {
        lock.lock()
        let shouldResume = !resumed
        resumed = true
        lock.unlock()
        guard shouldResume else { return }
        continuation.resume(throwing: error)
    }
}
