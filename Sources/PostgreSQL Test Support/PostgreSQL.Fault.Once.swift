#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import Synchronization

    extension PostgreSQL.Fault {
        /// Resumes a continuation once, with whichever outcome comes first.
        final class Once: Sendable {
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
