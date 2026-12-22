#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Connection.Core.Outcome {
        final class Box: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: written once by the task that read the answer and read once by the thread that waited on a gate; no await inside.
            private let value = Mutex<Result<PostgreSQL.Link.Outcome, PostgreSQL.Error>?>(nil)
        }
    }

    extension PostgreSQL.Connection.Core.Outcome.Box {
        func put(_ result: Result<PostgreSQL.Link.Outcome, PostgreSQL.Error>) {
            value.withLock { $0 = result }
        }

        func take() -> Result<PostgreSQL.Link.Outcome, PostgreSQL.Error> {
            guard let result = value.withLock({ $0 }) else { preconditionFailure("the gate opened before the answer was put") }
            return result
        }
    }
#endif
