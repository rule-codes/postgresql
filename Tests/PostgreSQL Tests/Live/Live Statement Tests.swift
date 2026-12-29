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
        @Suite(.serialized, .timeLimit(.minutes(1)), .postgreSQL(setUp: Fixtures.schema))
        struct `Live statements` {
            typealias Account = Fixtures.Account

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `insert, update and delete return their rows`() async throws {
                let (inserted, updated, deleted, remaining) = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    let inserted = try Account.insert { Account(id: 1, owner: "ada", balance: 10) }.returning(\.self).fetch.all(connection)
                    let updated = try Account.where { $0.id.eq(1) }.update { $0.balance += 5 }.returning { $0.balance }.fetch.all(connection)
                    let deleted = try Account.where { $0.id.eq(1) }.delete().returning { $0.owner }.fetch.all(connection)
                    return (inserted, updated, deleted, try Account.fetch.count(connection))
                }
                #expect(inserted == [Account(id: 1, owner: "ada", balance: 10)])
                #expect(updated == [15])
                #expect(deleted == ["ada"])
                #expect(remaining == 0)
            }

            @Test func `a trigger function whose body contains $function$ is created as written`() async throws {
                let body = "BEGIN RAISE NOTICE '$function$'; RETURN NEW; END;"
                let function = PostgreSQL.Function(try PostgreSQL.Identifier("quoted"))
                let source = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try function.create(body: body).execute(connection)
                    return try connection.fetchAll("SELECT prosrc FROM pg_proc WHERE proname = 'quoted'") {
                        row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0)
                    }
                }
                #expect(source == [.text("\n\(body)\n")])
            }

            @Test func `an upsert updates the conflicting row`() async throws {
                let accounts = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert { Account(id: 2, owner: "bob", balance: 1) }.execute(connection)
                    try Account.upsert { Account(id: 2, owner: "bob", balance: 99) }.execute(connection)
                    try Account.upsert { Account(id: 3, owner: "cy", balance: 3) }.execute(connection)
                    return try Account.order(by: \.id).fetch.all(connection)
                }
                #expect(accounts == [Account(id: 2, owner: "bob", balance: 99), Account(id: 3, owner: "cy", balance: 3)])
                _ = try await database.execute(#"DELETE FROM "accounts""#)
            }
        }
    }

    extension `Live Tests` {
        @Suite(.serialized, .timeLimit(.minutes(1)), .postgreSQL(setUp: Fixtures.schema))
        struct `Live transactions` {
            typealias Account = Fixtures.Account

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            func count() async throws -> Cardinal {
                try await database.read { connection throws(ISO.`9075`.`3`.Error) in try Account.fetch.count(connection) }
            }

            @Test func `withRollback discards its writes`() async throws {
                let inside = try await database.withRollback { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert { Account(id: 10, owner: "tmp", balance: 0) }.execute(connection)
                    return try Account.fetch.count(connection)
                }
                #expect(inside == 1)
                #expect(try await count() == 0)
            }

            @Test func `a failing write rolls back`() async throws {
                await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try Account.insert { Account(id: 11, owner: "a", balance: 0) }.execute(connection)
                        try Account.insert { Account(id: 11, owner: "duplicate", balance: 0) }.execute(connection)
                    }
                }
                #expect(try await count() == 0)
            }

            @Test func `a failed savepoint keeps the outer transaction`() async throws {
                let owners = try await database.withRollback { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert { Account(id: 12, owner: "kept", balance: 0) }.execute(connection)
                    do {
                        try connection.savepoint { connection throws(ISO.`9075`.`3`.Error) in
                            try Account.insert { Account(id: 13, owner: "undone", balance: 0) }.execute(connection)
                            try Account.insert { Account(id: 13, owner: "duplicate", balance: 0) }.execute(connection)
                        }
                    } catch {}
                    try connection.savepoint("named") { connection throws(ISO.`9075`.`3`.Error) in
                        try Account.insert { Account(id: 14, owner: "released", balance: 0) }.execute(connection)
                    }
                    return try Account.order(by: \.id).select(\.owner).fetch.all(connection)
                }
                #expect(owners == ["kept", "released"])
            }

            @Test func `a serializable write commits`() async throws {
                try await database.write(isolation: .serializable) { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.insert { Account(id: 15, owner: "serial", balance: 0) }.execute(connection)
                }
                #expect(try await count() == 1)
                _ = try await database.execute(#"DELETE FROM "accounts""#)
            }
        }
    }

    extension `Live Tests` {
        @Suite(.serialized, .timeLimit(.minutes(1)), .postgreSQL(setUp: Fixtures.schema))
        struct `Live cursors` {
            typealias Score = Fixtures.Score

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `a cursor fetches every row in batches`() async throws {
                let (batched, closedEarly) = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    _ = try connection.execute(#"INSERT INTO "scores" ("player", "points") SELECT 'p' || n, n FROM generate_series(1, 25) AS n"#)
                    var cursor = try Score.order(by: \.points).cursor(connection, batch: 10)
                    let batched = try cursor.all().map(\.points)
                    var partial = try Score.order(by: \.points).select(\.points).cursor(connection, batch: 4)
                    let first = try partial.next()
                    try partial.close()
                    return (batched, first)
                }
                #expect(batched == Array(1...25))
                #expect(closedEarly == 1)
            }
        }
    }
#endif
