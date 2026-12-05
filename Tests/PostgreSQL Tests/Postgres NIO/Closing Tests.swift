#if PostgresNIO && !os(Windows)
    import PostgreSQL
    import Synchronization
    import Testing

    extension `Engine Tests` {
        @Suite struct `A connection's close` {
            final class Held: Sendable {}

            @Test func `holds nothing of a statement whose wait is over`() {
                let closing = PostgreSQL.Connection.Closing()
                weak var released: Held?
                do {
                    let held = Held()
                    released = held
                    closing.watch { _ = held }
                    closing.withdraw()
                }
                #expect(released == nil)
            }

            @Test func `fails the statement that waits, once`() {
                let closing = PostgreSQL.Connection.Closing()
                let failures = Mutex(0)
                closing.watch { failures.withLock { $0 += 1 } }
                closing.close()
                closing.close()
                #expect(failures.withLock { $0 } == 1)
            }

            @Test func `does not fail a statement whose wait is over`() {
                let closing = PostgreSQL.Connection.Closing()
                let failures = Mutex(0)
                closing.watch { failures.withLock { $0 += 1 } }
                closing.withdraw()
                closing.close()
                #expect(failures.withLock { $0 } == 0)
            }

            @Test func `fails at once a statement that starts on a closed connection`() {
                let closing = PostgreSQL.Connection.Closing()
                closing.close()
                let failures = Mutex(0)
                closing.watch { failures.withLock { $0 += 1 } }
                #expect(failures.withLock { $0 } == 1)
            }
        }
    }
#endif
