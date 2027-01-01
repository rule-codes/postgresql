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

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live types` {
            typealias Sample = Fixtures.Sample
            typealias Article = Fixtures.Article

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            func values(_ statement: ISO.`9075`.`2`.Fragment) async throws -> [ISO.`9075`.`2`.Value] {
                try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) in
                        try row.columns.indices.map { index throws(ISO.`9075`.`3`.Error) in try row.value(at: Ordinal(UInt(index))) }
                    }
                }
                .flatMap(\.self)
            }

            func decoded<Value: SQL.Query.Decodable & Sendable>(_ statement: ISO.`9075`.`2`.Fragment, as _: Value.Type) async throws -> Value {
                let values = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) in
                        var decoder = SQL.Query.Decoding.Row(row: row)
                        do throws(SQL.Query.Decoding.Error) {
                            return try Value(decoder: &decoder)
                        } catch {
                            throw .decoding("\(error)")
                        }
                    }
                }
                return try #require(values.first)
            }

            func plan(_ statements: [ISO.`9075`.`2`.Fragment], explaining query: ISO.`9075`.`2`.Fragment) async throws -> String {
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in statements { _ = try connection.execute(statement) }
                    _ = try connection.execute("SET LOCAL enable_seqscan = off")
                    return try connection.fetchAll("EXPLAIN \(query)") { row throws(ISO.`9075`.`3`.Error) -> String in
                        guard case .text(let line) = try row.value(at: 0) else { return "" }
                        return line
                    }
                    .joined(separator: "\n")
                }
            }

            @Test func `an array keeps its NULL elements`() async throws {
                #expect(try await values("SELECT ARRAY[1, NULL, 3]::bigint[]") == [.array([.int(1), .null, .int(3)], of: .int)])
                let array = try await decoded("SELECT ARRAY[1, NULL, 3]::bigint[]", as: PostgreSQL.Array<Int?>.self)
                #expect(array.elements == [1, nil, 3])
            }

            @Test func `an array of doubles keeps infinity and NaN`() async throws {
                let array = try await decoded("SELECT ARRAY['Infinity', '-Infinity', 'NaN', '-1.5']::float8[]", as: PostgreSQL.Array<Double>.self)
                #expect(array.elements.count == 4)
                #expect(array.elements[0] == .infinity)
                #expect(array.elements[1] == -.infinity)
                #expect(array.elements[2].isNaN)
                #expect(array.elements[3] == -1.5)
            }

            @Test func `arrays of numeric, jsonb, json, bytea and oid are read`() async throws {
                let values = try await values(
                    #"SELECT ARRAY[1.50, NULL]::numeric[], ARRAY['{"a":1}']::jsonb[], ARRAY['[2]']::json[], ARRAY['\x00ff']::bytea[], ARRAY[7]::oid[]"#
                )
                #expect(
                    values == [
                        .array([.decimal("1.50"), .null], of: .decimal),
                        .array([.json([Byte](utf8: #"{"a": 1}"#))], of: .json),
                        .array([.json([Byte](utf8: "[2]"))], of: .json),
                        .array([.blob([0x00, 0xFF].map(Byte.init(bitPattern:)))], of: .blob),
                        .array([.int(7)], of: .int),
                    ]
                )
                let decimals = try await decoded("SELECT ARRAY[1.50, NULL]::numeric[]", as: PostgreSQL.Array<Double?>.self)
                #expect(decimals.elements == [1.5, nil])
            }

            @Test func `an array of two dimensions nests one array in another`() async throws {
                #expect(
                    try await values("SELECT ARRAY[[1, 2], [3, NULL]]::int4[]")
                        == [.array([.array([.int(1), .int(2)], of: .int), .array([.int(3), .null], of: .int)], of: .int)]
                )
            }

            @Test func `a tsvector and a tsquery read as the text PostgreSQL writes for them`() async throws {
                let values = try await values(
                    #"""
                    SELECT v, v::text, q, q::text FROM (
                      SELECT setweight(to_tsvector('simple', 'it''s a b\c fat'), 'A') || to_tsvector('simple', 'cat') AS v,
                             to_tsquery('simple', 'fat:*AB & !(cat | rat) & (dog <-> bone) & (a <2> b)') AS q
                    ) AS s
                    """#
                )
                #expect(values.count == 4)
                #expect(values[0] == values[1])
                #expect(values[2] == values[3])
                let vector = try await decoded("SELECT to_tsvector('english', 'The fat cats')", as: PostgreSQL.Search.Vector.self)
                #expect(vector.text == "'cat':3 'fat':2")
            }

            @Test func `raw JSON is its own type, and a typed result decodes`() async throws {
                let text = try await decoded(#"SELECT '{"b": 2, "a": [1]}'::jsonb"#, as: PostgreSQL.JSON.Text.self)
                #expect(text.description == #"{"a": [1], "b": 2}"#)
                let draft = try Fixtures.sample("typed json")
                let typed = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try Sample.insert { draft }.execute(connection)
                    return try Sample.where { $0.name.eq("typed json") }
                        .select { $0.settings.value(at: ["volume"]).decoded(as: Int.self) }
                        .fetch.all(connection)
                }
                #expect(typed == [draft.settings["volume"]])
            }

            @Test func `a change payload decodes array, bytea, JSONB and timestamp columns`() async throws {
                let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Sample>>(changes: try PostgreSQL.Identifier("sample_changes"))
                let database = try database
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.install(on: Sample.self) {
                        try statement.execute(connection)
                    }
                }
                let draft = try Fixtures.sample("payload")
                let change = try await database.listen(on: channel) { stream throws(ISO.`9075`.`3`.Error) in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try Sample.insert { draft }.execute(connection)
                    }
                    var iterator = stream.makeAsyncIterator()
                    return try await iterator.next()
                }
                let new = try #require(change?.new)
                #expect(new.tags == draft.tags)
                #expect(new.bytes == draft.bytes)
                #expect(new.settings == draft.settings)
                #expect(new.createdAt == draft.createdAt)
                try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    for statement in channel.uninstall(on: Sample.self) {
                        try statement.execute(connection)
                    }
                }
            }

            @Test func `a JSON path index serves the path a query reads`() async throws {
                let query = Sample.where { $0.settings.extract(["volume"]).eq(PostgreSQL.JSON.Text("7")) }.select(\.id)
                let plan = try await plan(
                    [Sample.index(.btree, name: "samples_volume", on: \.settings, path: ["volume"]).fragment],
                    explaining: query.fragment
                )
                #expect(plan.contains("samples_volume"), "\(plan)")
            }

            @Test func `a search index serves the search the engine runs`() async throws {
                let engine = SQL.Search.Engine.postgresql(.english)
                let column = SQL.Search.Column(\Article.Definition.body)
                let query = Article.where { _ in engine.matches(column, SQL.Search.Query.Group("fat")) }.select(\.id)
                let plan = try await plan(
                    [Article.index(name: "articles_search", searching: \.body, configuration: .english).fragment],
                    explaining: query.fragment
                )
                #expect(plan.contains("articles_search"), "\(plan)")
            }
        }
    }
#endif
