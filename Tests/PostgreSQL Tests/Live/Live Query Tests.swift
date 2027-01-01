#if Socket && !os(Windows)
    import Byte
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
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema + Fixtures.seed))
        struct `Live queries` {
            typealias Score = Fixtures.Score
            typealias Article = Fixtures.Article
            typealias Sample = Fixtures.Sample

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `window functions rank within partitions`() async throws {
                let ranks = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Score
                        .select { ($0.player, $0.points, SQL.Window.rank().over { $0.partition(by: Score.columns.player).order(by: Score.columns.points.desc()) }) }
                        .order { $0.player }
                        .order { $0.points.desc() }
                        .fetch.all(connection)
                }
                #expect(ranks.map(\.2) == [1, 2, 3, 1, 2])
            }

            @Test func `a named window is shared by functions`() async throws {
                let rows = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Score
                        .select { ($0.points, SQL.Window.rowNumber().over("by_points")) }
                        .window("by_points") { $0.order(by: Score.columns.points) }
                        .order(by: \.points)
                        .fetch.all(connection)
                }
                #expect(rows.map(\.1) == [1, 2, 3, 4, 5])
            }

            @Test func `a running sum uses a frame`() async throws {
                let sums = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Score
                        .select { SQL.Window.Function(aggregate: $0.points.sum()).over { $0.order(by: Score.columns.points).rows(between: .unboundedPreceding, and: .currentRow) } }
                        .order(by: \.points)
                        .fetch.all(connection)
                }
                #expect(sums == [10, 30, 60, 100, 150])
            }

            @Test func `the day of a timestamp, days added and subtracted, an integer as text and an ordered string aggregate`() async throws {
                let instant = try Time.Instant(secondsSinceUnixEpoch: 1_767_275_110, nanosecondFraction: 250_000_000)
                var draft = try Fixtures.sample("days")
                draft.createdAt = instant
                let row = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.insert { draft }.execute(connection)
                    return try Sample.where { $0.name.eq("days") }
                        .select { ($0.createdAt.day(), $0.createdAt.adding(days: 3), $0.createdAt.subtracting(days: 3), $0.count.text()) }
                        .fetch.one(connection)
                }
                let joined = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.where { $0.name.eq("days") }.select { $0.name.concatenated(separator: ", ", order: $0.name) }.fetch.one(connection)
                }
                let day = try Time.Instant(secondsSinceUnixEpoch: 1_767_225_600, nanosecondFraction: 0)
                #expect(row?.0 == day)
                #expect(row?.1 == (try Time.Instant(secondsSinceUnixEpoch: 1_767_275_110 + 259_200, nanosecondFraction: 250_000_000)))
                #expect(row?.2 == (try Time.Instant(secondsSinceUnixEpoch: 1_767_275_110 - 259_200, nanosecondFraction: 250_000_000)))
                #expect(row?.3 == "1")
                #expect(joined == "days")
            }

            @Test func `aggregates group and round`() async throws {
                let (agg, deviation, rounded) = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    (
                        try Score.group(by: \.player).select { ($0.player, $0.points.array(order: $0.points.asc()), $0.points.joined("-", order: $0.points.asc())) }
                            .order(by: \.player)
                            .fetch.all(connection),
                        try Score.select { $0.points.stddev() }.fetch.one(connection),
                        try Score.where { $0.points.eq(10) }.select { ($0.points.cast() / 3.0).round(2) }.fetch.one(connection)
                    )
                }
                #expect(agg.map(\.0) == ["ada", "bob"])
                #expect(agg.map(\.1) == [[20, 30, 50], [10, 40]])
                #expect(agg.map(\.2) == ["20-30-50", "10-40"])
                #expect(abs((deviation.flatMap { $0 } ?? 0) - 15.811) < 0.001)
                #expect(rounded == 3.33)
            }

            @Test func `full-text search matches and ranks`() async throws {
                let titles = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try Article
                        .where { $0.body.matches(PostgreSQL.Search.query("swift databases", configuration: .english), configuration: .english) }
                        .select { ($0.title, PostgreSQL.Search.vector($0.body, configuration: .english).rank(PostgreSQL.Search.query("swift", configuration: .english))) }
                        .order(by: \.title)
                        .fetch.all(connection)
                }
                #expect(titles.map(\.0) == ["Swift and databases"])
                #expect(titles.allSatisfy { $0.1 > 0 })
            }

            @Test func `JSONB operators read and edit documents`() async throws {
                let draft = try Fixtures.sample("json")
                let (volume, hasVolume, contained, edited) = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.insert { draft }.execute(connection)
                    let sample = Sample.where { $0.name.eq("json") }
                    return (
                        try sample.select { $0.settings.field("volume", as: String.self) }.fetch.one(connection),
                        try sample.select { $0.settings.hasKey("volume") }.fetch.one(connection),
                        try sample.select { $0.settings.contains(["volume": 7]) }.fetch.one(connection),
                        try sample.select { $0.settings.concat(["bass": 2]).removing("volume") }.fetch.one(connection)
                    )
                }
                #expect(volume == "7")
                #expect(hasVolume == true)
                #expect(contained == true)
                #expect(edited == ["bass": 2])
            }
        }
    }

    extension `Live Tests`.Fixtures {
        static let seed: [ISO.`9075`.`2`.Fragment] = [
            #"INSERT INTO "scores" ("player", "points") VALUES ('bob', 10), ('ada', 20), ('ada', 30), ('bob', 40), ('ada', 50)"#,
            #"""
            INSERT INTO "articles" ("title", "body") VALUES
              ('Swift and databases', 'Swift talks to databases through typed queries'),
              ('Gardening', 'Tomatoes need sun and water')
            """#,
        ]
    }
#endif
