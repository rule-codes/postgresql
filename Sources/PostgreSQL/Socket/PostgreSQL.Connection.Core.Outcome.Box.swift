#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Connection.Core.Outcome {
        final class Box: Sendable {
            // SAFETY: written once by the task that read the answer and read once by the thread that waited on a gate; no await inside.
            private let value = Mutex<Result<PostgreSQL.Link.Outcome, PostgreSQL.Error>>(
                .failure(PostgreSQL.Error(kind: .closed, message: "the connection closed before the server answered"))
            )
        }
    }

    extension PostgreSQL.Connection.Core.Outcome.Box {
        func put(_ result: Result<PostgreSQL.Link.Outcome, PostgreSQL.Error>) {
            value.withLock { $0 = result }
        }

        func take() -> Result<PostgreSQL.Link.Outcome, PostgreSQL.Error> {
            value.withLock { $0 }
        }
    }
#endif
