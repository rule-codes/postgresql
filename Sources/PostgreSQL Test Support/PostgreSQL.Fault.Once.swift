#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Fault {
        final class Once: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: set inside withCheckedContinuation's synchronous body and resumed once by whichever of two tasks ends first; no await inside.
            private let continuation = Mutex<CheckedContinuation<Outcome, Never>?>(nil)
        }
    }

    extension PostgreSQL.Fault.Once {
        func set(_ continuation: CheckedContinuation<PostgreSQL.Fault.Outcome, Never>) {
            self.continuation.withLock { $0 = continuation }
        }

        func resume(_ outcome: PostgreSQL.Fault.Outcome) {
            continuation.withLock { continuation in
                defer { continuation = nil }
                return continuation
            }?.resume(returning: outcome)
        }
    }
#endif
