#if Socket && !os(Windows)
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live aggregates` {
            typealias Score = Fixtures.Score

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            func seed() async throws {
                _ = try await database.execute(#"INSERT INTO "scores" ("player", "points") VALUES ('a', 1), ('b', 3), ('c', 100)"#)
            }

            func answer<Value: SQL.Query.Representable & SQL.Query.Decodable>(
                _ select: SQL.Select<Value, Score, ()>
            ) async throws -> Value.QueryOutput where Value.QueryOutput: Sendable {
                try await Fixtures.value(of: SQL.Expression("(\(select.query))", as: Value.self))
            }

            @Test func `the array of filtered rows`() async throws {
                try await seed()
                let select = Score.where { $0.points.lt(10) }.array(of: { $0.points }, filter: { $0.points.gt(1) })
                #expect(try await answer(select) == [3])
            }

            @Test func `the variance and the deviation of the rows a query keeps`() async throws {
                try await seed()
                let low = Score.where { $0.points.lt(10) }
                #expect(try await answer(low.variance(of: { $0.points })) == 2)
                #expect(try await answer(low.variance(of: { $0.points }, filter: { $0.points.gt(1) })) == nil)
                let deviation = try await answer(low.stddev(of: { $0.points }))
                #expect(deviation.map { abs($0 - 2.0.squareRoot()) < 1e-9 } == true)
            }

            @Test func `the variance of a table, and the deviation of its filtered rows`() async throws {
                try await seed()
                let variance = try await answer(Score.variance(of: { $0.points }))
                #expect(variance.map { abs($0 - (3_202.0 + 1.0 / 3.0)) < 1e-6 } == true)
                let chosen = Score.stddev(of: { $0.points }, filter: { $0.points.lt(10) })
                #expect(try await answer(chosen).map { abs($0 - 2.0.squareRoot()) < 1e-9 } == true)
            }
        }
    }
#endif
