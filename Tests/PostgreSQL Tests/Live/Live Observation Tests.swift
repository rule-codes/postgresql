#if PostgresNIO && !os(Windows)
    import Cardinal
    import ISO_9075_Call_Level_Interface
    import ISO_9075
    import PostgreSQL
    import PostgreSQL_Test_Support
    import SQL
    import Synchronization
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .postgreSQL(configuration: .test, setUp: Fixtures.schema))
        struct `Live observations` {
            typealias Account = Fixtures.Account

            @Test(.timeLimit(.minutes(1))) func `an observer is told each statement with its text and rows`() async throws {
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
            }
        }
    }
#endif
