#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Heartbeat: Sendable {
            let limit: Duration
            private let waiting = Atomic<Bool>(false)
            private let silent = Atomic<Bool>(false)

            init(limit: Duration) {
                self.limit = limit
            }
        }
    }

    extension PostgreSQL.Database.Heartbeat {
        var isWaiting: Bool { waiting.load(ordering: .acquiring) }

        func asked() {
            waiting.store(true, ordering: .releasing)
        }

        func answered() {
            waiting.store(false, ordering: .releasing)
        }

        func silenced() {
            silent.store(true, ordering: .releasing)
        }

        func failure(_ error: PostgreSQL.Error, on channel: Swift.String) -> Swift.String {
            silent.load(ordering: .acquiring)
                ? "the server did not answer in \(limit) while listening on \(channel): the connection was closed"
                : "\(error) while listening on \(channel)"
        }
    }
#endif
