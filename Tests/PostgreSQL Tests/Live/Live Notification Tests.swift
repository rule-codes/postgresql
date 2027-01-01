#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live notifications` {
            typealias Account = Fixtures.Account

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `a typed stream receives a notification`() async throws {
                let channel = PostgreSQL.Notification.Channel(try PostgreSQL.Identifier("greetings"))
                let database = try database
                let received = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try channel.notify("hello").execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                #expect(received == "hello")
            }

            @Test func `a channel whose name holds a quote receives its notifications`() async throws {
                let channel = PostgreSQL.Notification.Channel(try PostgreSQL.Identifier("the \"loud\" one"))
                let database = try database
                let received = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try channel.notify("hello").execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                #expect(received == "hello")
            }

            @Test func `a trigger notifies each change with its rows`() async throws {
                let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Account>>(changes: try PostgreSQL.Identifier("account_changes"))
                let database = try database
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.install(on: Account.self, rows: .both) {
                        try statement.execute(connection)
                    }
                }
                let changes = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try Account.insert { Account(id: 1, owner: "ada", balance: 1) }.execute(connection)
                        try Account.where { $0.id.eq(1) }.update { $0.balance = 2 }.execute(connection)
                        try Account.where { $0.id.eq(1) }.delete().execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    var changes: [PostgreSQL.Notification.Change<Account>] = []
                    while changes.count < 3, let change = try await iterator.next() {
                        changes.append(change)
                    }
                    return changes
                }
                #expect(
                    changes == [
                        PostgreSQL.Notification.Change(operation: .insert, new: Account(id: 1, owner: "ada", balance: 1), old: nil),
                        PostgreSQL.Notification.Change(
                            operation: .update,
                            new: Account(id: 1, owner: "ada", balance: 2),
                            old: Account(id: 1, owner: "ada", balance: 1)
                        ),
                        PostgreSQL.Notification.Change(operation: .delete, new: nil, old: Account(id: 1, owner: "ada", balance: 2)),
                    ]
                )
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.uninstall(on: Account.self) {
                        try statement.execute(connection)
                    }
                }
            }

            @Test func `a row too large to notify is written, and its change names only the operation`() async throws {
                let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Account>>(changes: try PostgreSQL.Identifier("large_changes"))
                let database = try database
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.install(on: Account.self) {
                        try statement.execute(connection)
                    }
                }
                let owner = String(repeating: "a", count: 9_000)
                let change = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try Account.insert { Account(id: 7, owner: owner, balance: 1) }.execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                #expect(change == PostgreSQL.Notification.Change(operation: .insert, new: nil, old: nil))
                let stored = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Account.where { $0.id.eq(7) }.fetch.count(connection)
                }
                #expect(stored == 1)
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.uninstall(on: Account.self) {
                        try statement.execute(connection)
                    }
                }
            }

            @Test func `a client notify of a change decodes like a trigger`() async throws {
                let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Account>>(changes: try PostgreSQL.Identifier("manual_changes"))
                let database = try database
                let change = PostgreSQL.Notification.Change(operation: .insert, new: Account(id: 9, owner: "zed", balance: 4), old: nil)
                let received = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try channel.notify(change).execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                #expect(received == change)
            }
        }
    }
#endif
