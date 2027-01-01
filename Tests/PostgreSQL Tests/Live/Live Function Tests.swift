#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing
    import Time

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live functions` {
            typealias Sample = Fixtures.Sample
            typealias Account = Fixtures.Account

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `age reads as the text of an interval`() async throws {
                let draft = try Fixtures.sample("age")
                let ages = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.insert { draft }.execute(connection)
                    return try Sample.where { $0.name.eq("age") }.select { $0.createdAt.age(from: $0.createdAt) }.fetch.all(connection)
                }
                #expect(ages == ["00:00:00"])
            }

            @Test func `each reads the pairs of a JSONB object`() async throws {
                let draft = try Fixtures.sample("each")
                let pairs = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.insert { draft }.execute(connection)
                    return try connection.fetchAll(
                        "SELECT (\(Sample.columns.settings.each(as: String.self))).* FROM \(Sample.self) WHERE \(Sample.columns.name) = 'each'"
                    ) { row throws(ISO.`9075`.`3`.Error) in
                        [try row.value(at: 0), try row.value(at: 1)]
                    }
                }
                #expect(pairs == [[.text("volume"), .text("7")]])
            }

            @Test func `date and timestamp columns read as instants in UTC`() async throws {
                let values = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll(
                        "SELECT DATE '2026-01-02', TIMESTAMP '2026-01-02 03:04:05'"
                    ) { row throws(ISO.`9075`.`3`.Error) in
                        [try row.value(at: 0), try row.value(at: 1)]
                    }
                }
                #expect(
                    values == [
                        [
                            .timestamp(Time.Instant(secondsSinceUnixEpoch: 1_767_312_000)),
                            .timestamp(Time.Instant(secondsSinceUnixEpoch: 1_767_323_045)),
                        ]
                    ]
                )
            }

            @Test func `a conditional trigger with a long generated name installs`() async throws {
                let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Account>>(
                    changes: try PostgreSQL.Identifier(String(repeating: "l", count: 60))
                )
                let trigger = PostgreSQL.Trigger<Account>(
                    try PostgreSQL.Identifier("accounts_large"),
                    .after,
                    [.update],
                    when: #"NEW."balance" > 100"#,
                    executing: channel.function(on: Account.self)
                )
                let triggers = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.install(on: Account.self) {
                        try statement.execute(connection)
                    }
                    try trigger.create().execute(connection)
                    return try connection.fetchAll(
                        "SELECT tgname FROM pg_trigger WHERE tgrelid = 'accounts'::regclass AND NOT tgisinternal ORDER BY tgname"
                    ) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                #expect(triggers == [.text("accounts_large"), .text(channel.trigger(on: Account.self).name)])
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try trigger.drop().execute(connection)
                    for statement in channel.uninstall(on: Account.self) {
                        try statement.execute(connection)
                    }
                }
            }
        }
    }
#endif
