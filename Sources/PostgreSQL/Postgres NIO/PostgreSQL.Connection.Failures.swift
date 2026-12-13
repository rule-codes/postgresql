#if PostgresNIO && !os(Windows)
    import PostgreSQL_SQL
    import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Connection {
        final class Failures: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: written and read on synchronous statement paths that map errors; no await inside.
            private let last = Mutex<(PostgreSQL.Error, ISO.`9075`.Error)?>(nil)
        }
    }

    extension PostgreSQL.Connection.Failures {
        func record(_ failure: PostgreSQL.Error, as reported: ISO.`9075`.Error) {
            last.withLock { $0 = (failure, reported) }
        }

        func original(of error: ISO.`9075`.Error) -> PostgreSQL.Error? {
            last.withLock { last in last.flatMap { $0.1 == error ? $0.0 : nil } }
        }
    }
#endif
