#if PostgresNIO && !os(Windows)
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Closings: Sendable {
            private let open = Mutex<[ObjectIdentifier: PostgreSQL.Connection.Closing]>([:])
        }
    }

    extension PostgreSQL.Database.Closings {
        func closing(of postgres: PostgresConnection) -> PostgreSQL.Connection.Closing {
            let id = ObjectIdentifier(postgres)
            let (closing, new): (PostgreSQL.Connection.Closing, Bool) = open.withLock { open in
                if let closing = open[id] { return (closing, false) }
                let closing = PostgreSQL.Connection.Closing()
                open[id] = closing
                return (closing, true)
            }
            if new {
                postgres.closeFuture.whenComplete { [self] _ in
                    open.withLock { $0[id] = nil }
                    closing.close()
                }
            }
            return closing
        }
    }
#endif
