#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Proxy
    import PostgreSQL_Test_Support
    import SQL
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .timeLimit(.minutes(1)), .postgreSQL(configuration: .test, setUp: []))
        struct `Live faults` {
            @Test(arguments: PostgreSQL.Fault.allCases)
            func `the database gets through the fault`(_ fault: PostgreSQL.Fault) async throws {
                await fault.check(configuration: PostgreSQL.Test.Database.database.configuration)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a cancelled task's statement ends at the server, and its connection serves the next request`() async {
                await PostgreSQL.Test.Cancellation.check(configuration: PostgreSQL.Test.Database.database.configuration)
            }

            @Test func `a statement that outwaits its limit fails with a timeout, and the next read gets a new connection`() async throws {
                var configuration = PostgreSQL.Test.Database.database.configuration
                configuration.poolSize = 1
                configuration.timeout.statement = .milliseconds(500)
                let database = try PostgreSQL.Database(configuration: configuration)
                let start = ContinuousClock.now
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await database.read { connection throws(PostgreSQL.Error) in
                        _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT pg_sleep(5)") }
                    }
                }
                #expect(ContinuousClock.now - start < .seconds(3), "the timeout came, and the connection closed, well before the statement ended")
                #expect(error?.kind == .timeout)
                #expect(error?.statement == "SELECT pg_sleep(5)")
                let answer = try await database.read { connection in
                    try connection.fetchAll("SELECT 1") { row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0) }
                }
                #expect(answer == [.int(1)])
                await database.close()
            }

            @Test func `the server gives up a statement that outwaited its limit`() async throws {
                var configuration = PostgreSQL.Test.Database.database.configuration
                configuration.poolSize = 2
                configuration.timeout.statement = .milliseconds(500)
                let database = try PostgreSQL.Database(configuration: configuration)
                await #expect(throws: PostgreSQL.Error.self) {
                    try await database.read { connection throws(PostgreSQL.Error) in
                        _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT pg_sleep(20)") }
                    }
                }
                try await Task.sleep(for: .seconds(3))
                let running = try await database.read { connection in
                    try connection.fetchAll("SELECT COUNT(*) FROM pg_stat_activity WHERE state = 'active' AND query = 'SELECT pg_sleep(20)'") {
                        row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0)
                    }
                }
                #expect(running == [.int(0)])
                await database.close()
            }

            @Test(.timeLimit(.minutes(1)))
            func `a read after the idle connections were closed gets a new connection and succeeds`() async throws {
                let proxy = try await PostgreSQL.Proxy(to: PostgreSQL.Test.Database.database.configuration)
                var configuration = proxy.configuration
                configuration.poolSize = 4
                let database = try PostgreSQL.Database(configuration: configuration)
                let one = { @Sendable () async throws(ISO.`9075`.`3`.Error) -> [ISO.`9075`.`2`.Value] in
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.fetchAll("SELECT 1") { row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0) }
                    }
                }
                try await withThrowingTaskGroup { group in
                    for _ in 0..<4 { group.addTask { _ = try await one() } }
                    try await group.waitForAll()
                }
                let opened = proxy.forwarded
                await proxy.cut()
                for _ in 0..<4 {
                    #expect(try await one() == [.int(1)])
                }
                #expect(proxy.forwarded > opened, "the pool opened a new connection")
                await proxy.close()
                await database.close()
            }

            @Test(.timeLimit(.minutes(1)))
            func `a listener whose connection goes silent ends with an error`() async throws {
                let proxy = try await PostgreSQL.Proxy(to: PostgreSQL.Test.Database.database.configuration)
                var configuration = proxy.configuration
                configuration.timeout.statement = .seconds(1)
                let listening = try PostgreSQL.Database(configuration: configuration)
                let direct = PostgreSQL.Test.Database.database
                let channel = PostgreSQL.Notification.Channel("faults")
                let start = ContinuousClock.now
                let error = await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await listening.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                        try await direct.write { connection throws(ISO.`9075`.`3`.Error) in
                            try channel.notify("before").execute(connection)
                        }
                        var iterator = stream.makeAsyncIterator()
                        #expect(try await iterator.next() == "before")
                        proxy.silence(then: .forwarded)
                        return try await iterator.next()
                    }
                }
                #expect(ContinuousClock.now - start < .seconds(10))
                #expect("\(String(describing: error))".contains("did not answer"))
                await proxy.close()
                await listening.close()
            }
        }
    }
#endif
