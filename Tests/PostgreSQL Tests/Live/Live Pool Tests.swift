#if Socket && !os(Windows)
    import Cardinal
    import Clock
    import Clock_Concurrency
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    private final class Released: Sendable {
        private let flag = Atomic<Bool>(false)
        var isSet: Bool { flag.load(ordering: .acquiring) }
        func set() { flag.store(true, ordering: .releasing) }
    }

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: []))
        struct `Live pool` {
            static func database(
                connections: Cardinal = 1,
                statement: Duration = .seconds(30),
                clock: Clock.Test? = nil
            ) throws -> PostgreSQL.Database {
                var configuration = try PostgreSQL.Configuration.test
                configuration.poolSize = connections
                configuration.timeout.statement = statement
                guard let clock else { return try PostgreSQL.Database(configuration: configuration) }
                return try PostgreSQL.Database(configuration: configuration, clock: clock)
            }

            fileprivate static func hold(
                _ database: PostgreSQL.Database,
                until released: Released,
                telling holding: AsyncStream<Void>.Continuation
            ) async throws {
                defer { holding.finish() }
                try await database.read { connection in
                    holding.yield()
                    while !released.isSet {
                        _ = try connection.execute("SELECT pg_sleep(0.05)")
                    }
                }
            }

            @Test func `a task cancelled while it waits for a connection stops waiting`() async throws {
                let clock = Clock.Test()
                let database = try Self.database(clock: clock)
                let released = Released()
                defer { released.set() }
                let (holding, held) = AsyncStream<Void>.makeStream()
                let busy = Task { try await Self.hold(database, until: released, telling: held) }
                for await _ in holding { break }
                let waiting = Task { try await database.execute("SELECT 1") }
                try await clock.asleep()
                waiting.cancel()
                await #expect(throws: (any Swift.Error).self) { try await waiting.value }
                released.set()
                try await busy.value
                await database.close()
            }

            @Test func `closing the database refuses the work that waits for a connection`() async throws {
                let clock = Clock.Test()
                let database = try Self.database(clock: clock)
                let released = Released()
                defer { released.set() }
                let (holding, held) = AsyncStream<Void>.makeStream()
                let busy = Task { try await Self.hold(database, until: released, telling: held) }
                for await _ in holding { break }
                let waiting = Task { try await database.execute("SELECT 1") }
                try await clock.asleep()
                let closing = Task { await database.close() }
                await #expect(throws: (any Swift.Error).self) { try await waiting.value }
                released.set()
                try await busy.value
                await closing.value
            }

            @Test(.bug("https://github.com/rule-codes/Issues/issues/431")) func `a listener that the server keeps answering stays open past its heartbeat`() async throws {
                let database = try Self.database(connections: 2, statement: .seconds(1))
                let channel = PostgreSQL.Notification.Channel(try PostgreSQL.Identifier("beats"))
                let received = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    do {
                        try await Task.sleep(for: .milliseconds(2_500))
                    } catch {
                        throw .execution("\(error)")
                    }
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try channel.notify("late").execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                #expect(received == "late")
                await database.close()
            }
        }
    }
#endif
