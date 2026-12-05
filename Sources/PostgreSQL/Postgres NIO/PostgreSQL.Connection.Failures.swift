#if PostgresNIO && !os(Windows)
    import PostgreSQL_SQL
    import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Connection {
        /// The server's errors this connection reported as `ISO_9075.Error`, kept so that a read or write whose closure
        /// lets one escape throws it as the ``PostgreSQL/Error`` it was, SQLSTATE code included.
        final class Failures: Sendable {
            private let last = Mutex<(PostgreSQL.Error, ISO.`9075`.Error)?>(nil)
        }
    }

    extension PostgreSQL.Connection.Failures {
        func record(_ failure: PostgreSQL.Error, as reported: ISO.`9075`.Error) {
            last.withLock { $0 = (failure, reported) }
        }

        /// The ``PostgreSQL/Error`` that `error` reported, when it is the last one this connection threw.
        func original(of error: ISO.`9075`.Error) -> PostgreSQL.Error? {
            last.withLock { last in last.flatMap { $0.1 == error ? $0.0 : nil } }
        }
    }
#endif
