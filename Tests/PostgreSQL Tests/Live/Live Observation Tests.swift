#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Synchronization
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .postgreSQL(setUp: Fixtures.schema))
        struct `Live observations` {
            typealias Account = Fixtures.Account

            @Test(.timeLimit(.minutes(1))) func `an observer is told each statement with its text and rows`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let observed = Mutex<[SQL.Observation]>([])
                let database = try PostgreSQL.Database(
                    configuration: try PostgreSQL.Test.Database.database.configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                let accounts = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert {
                        Account(id: 11, owner: "ada", balance: 1)
                        Account(id: 12, owner: "bob", balance: 2)
                    }
                    .execute(connection)
                    let accounts = try Account.where { $0.id > 10 }.fetch.all(connection)
                    try Account.where { $0.id > 10 }.delete().execute(connection)
                    return accounts
                }
                await database.close()
                let observations = observed.withLock { $0 }
                let select = observations.first { $0.statement.hasPrefix("SELECT") && $0.statement.contains("accounts") }
                #expect(accounts.count == 2)
                #expect(select?.rows == 2)
                #expect(observations.contains { $0.statement.hasPrefix("INSERT") && $0.rows == 2 })
                #expect(observations.allSatisfy { $0.duration >= .zero })
                #expect(observations.allSatisfy { $0.failure == nil })
            }

            @Test(.timeLimit(.minutes(1))) func `an observer is told a failed statement with its failure`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let observed = Mutex<[SQL.Observation]>([])
                let database = try PostgreSQL.Database(
                    configuration: try PostgreSQL.Test.Database.database.configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                await #expect(throws: (any Swift.Error).self) {
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        _ = try connection.execute(#"SELECT * FROM "no such table""#)
                    }
                }
                await database.close()
                let failed = observed.withLock { $0 }.first { $0.statement.contains("no such table") }
                #expect(failed?.rows == 0)
                #expect(failed?.failure?.contains("no such table") == true)
            }

            @Test(.timeLimit(.minutes(1))) func `an observer is told a statement that ran out of time`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let observed = Mutex<[SQL.Observation]>([])
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.timeout.statement = .seconds(1)
                let database = try PostgreSQL.Database(
                    configuration: configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                await #expect(throws: (any Swift.Error).self) {
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        _ = try connection.execute("SELECT pg_sleep(5)")
                    }
                }
                await database.close()
                let slept = observed.withLock { $0 }.first { $0.statement.contains("pg_sleep") }
                #expect(slept?.failure != nil)
                #expect((slept?.duration ?? .zero) >= .milliseconds(900))
            }

            @Test(.timeLimit(.minutes(1))) func `a statement over its bound is logged, one within it is not`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let logged = Mutex<[String]>([])
                let database = try PostgreSQL.Database(configuration: try PostgreSQL.Test.Database.database.configuration)
                let subscription = database.log(over: .init(rows: 1, duration: .seconds(60))) { line in logged.withLock { $0.append(line) } }
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert {
                        Account(id: 21, owner: "ada", balance: 1)
                        Account(id: 22, owner: "bob", balance: 2)
                    }
                    .execute(connection)
                    _ = try Account.where { $0.id > 20 }.fetch.all(connection, maximum: 2)
                    _ = try Account.where { $0.id.eq(21) }.fetch.all(connection, maximum: 1)
                    try Account.where { $0.id > 20 }.delete().execute(connection)
                }
                subscription.cancel()
                await database.close()
                let lines = logged.withLock { $0 }
                let selects = lines.filter { $0.contains("SELECT") }
                #expect(selects.count == 1)
                #expect(selects.first?.contains("gave 2 rows") == true)
            }

            @Test(.timeLimit(.minutes(1))) func `a failed statement and one that ran out of time are each logged once, within the bound or not`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let logged = Mutex<[String]>([])
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.timeout.statement = .seconds(1)
                let database = try PostgreSQL.Database(configuration: configuration)
                let subscription = database.log(over: .init(rows: 1_000, duration: .seconds(60))) { line in logged.withLock { $0.append(line) } }
                for statement: ISO.`9075`.`2`.Fragment in [#"SELECT * FROM "no such table""#, "SELECT pg_sleep(5)"] {
                    await #expect(throws: (any Swift.Error).self) {
                        try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                            _ = try connection.execute(statement)
                        }
                    }
                }
                subscription.cancel()
                await database.close()
                let lines = logged.withLock { $0 }
                #expect(lines.filter { $0.contains("no such table") }.count == 1)
                #expect(lines.filter { $0.contains("pg_sleep") }.count == 1)
                #expect(lines.allSatisfy { $0.hasPrefix("postgresql: a statement failed with 0 rows in ") })
            }

            @Test(.timeLimit(.minutes(1))) func `a tally adds up each statement by its text, without its values, and starts again once taken`() async throws {
                let tally = SQL.Tally()
                let database = try PostgreSQL.Database(configuration: try PostgreSQL.Test.Database.database.configuration, observer: { tally.add($0) })
                for owner in ["ada of the tally", "bob of the tally"] {
                    _ = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try Account.where { $0.owner.eq(owner) }.fetch.all(connection, maximum: 1)
                            + Account.where { $0.owner.eq("a literal of the tally") }.fetch.all(connection, maximum: 1)
                    }
                }
                await database.close()
                let sums = tally.take(10)
                #expect(sums.count == 1)
                #expect(sums.first?.count == 4)
                #expect(sums.first?.failures == 0)
                #expect(sums.allSatisfy { !$0.statement.contains("tally") })
                #expect(sums.allSatisfy { $0.longest <= $0.total })
                #expect(tally.take(10).isEmpty)
            }

            @Test(.timeLimit(.minutes(1))) func `an observer is told how long a read waited for the one connection`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let waited = Mutex<[Duration]>([])
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.poolSize = 1
                let database = try PostgreSQL.Database(configuration: configuration)
                let subscription = database.observe(waits: { duration in waited.withLock { $0.append(duration) } })
                try await withThrowingTaskGroup(of: Void.self) { group in
                    for _ in 0..<2 {
                        group.addTask {
                            try await database.read { connection throws(ISO.`9075`.`3`.Error) in _ = try connection.execute("SELECT pg_sleep(0.3)") }
                        }
                    }
                    try await group.waitForAll()
                }
                subscription.cancel()
                await database.close()
                let waits = waited.withLock { $0 }.sorted()
                #expect(waits.count == 2)
                #expect((waits.first ?? .seconds(9)) < .milliseconds(200))
                #expect((waits.last ?? .zero) >= .milliseconds(250))
            }
        }
    }
#endif
