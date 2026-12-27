#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .timeLimit(.minutes(1)), .postgreSQL(configuration: .test, setUp: []))
        struct `Live pool` {
            static func database(connections: Cardinal = 1, statement: Duration = .seconds(30)) throws -> PostgreSQL.Database {
                var configuration = PostgreSQL.Configuration.test
                configuration.poolSize = connections
                configuration.timeout.statement = statement
                return try PostgreSQL.Database(configuration: configuration)
            }

            @Test func `a task cancelled while it waits for a connection stops waiting`() async throws {
                let database = try Self.database()
                async let busy = database.execute("SELECT pg_sleep(1)")
                try await Task.sleep(for: .milliseconds(300))
                let waiting = Task { try await database.execute("SELECT 1") }
                try await Task.sleep(for: .milliseconds(100))
                waiting.cancel()
                await #expect(throws: (any Swift.Error).self) { try await waiting.value }
                _ = try await busy
                await database.close()
            }

            @Test func `closing the database refuses the work that waits for a connection`() async throws {
                let database = try Self.database()
                async let busy = database.execute("SELECT pg_sleep(1)")
                try await Task.sleep(for: .milliseconds(300))
                let waiting = Task { try await database.execute("SELECT 1") }
                try await Task.sleep(for: .milliseconds(100))
                await database.close()
                await #expect(throws: (any Swift.Error).self) { try await waiting.value }
                _ = try await busy
            }

            @Test func `a listener that the server keeps answering stays open past its heartbeat`() async throws {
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
