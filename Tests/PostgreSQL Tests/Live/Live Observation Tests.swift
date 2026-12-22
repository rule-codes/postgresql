#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_Call_Level_Interface
    import ISO_9075
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Synchronization
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .postgreSQL(configuration: .test, setUp: Fixtures.schema))
        struct `Live observations` {
            typealias Account = Fixtures.Account

            @Test(.timeLimit(.minutes(1))) func `an observer is told each statement with its text and rows`() async throws {
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let observed = Mutex<[SQL.Observation]>([])
                let database = try PostgreSQL.Database(
                    configuration: PostgreSQL.Test.Database.database.configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                let accounts = try await database.write { connection throws(ISO.`9075`.Error) in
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
                    configuration: PostgreSQL.Test.Database.database.configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                await #expect(throws: (any Swift.Error).self) {
                    try await database.read { connection throws(ISO.`9075`.Error) in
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
                var configuration = PostgreSQL.Test.Database.database.configuration
                configuration.timeout.statement = .seconds(1)
                let database = try PostgreSQL.Database(
                    configuration: configuration,
                    observer: { observation in observed.withLock { $0.append(observation) } }
                )
                await #expect(throws: (any Swift.Error).self) {
                    try await database.read { connection throws(ISO.`9075`.Error) in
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
                let database = try PostgreSQL.Database(configuration: PostgreSQL.Test.Database.database.configuration)
                let subscription = database.log(over: .init(rows: 1, duration: .seconds(60))) { line in logged.withLock { $0.append(line) } }
                try await database.write { connection throws(ISO.`9075`.Error) in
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
        }
    }
#endif
