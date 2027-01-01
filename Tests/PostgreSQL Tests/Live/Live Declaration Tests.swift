#if Socket && !os(Windows)
    import Byte
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Macros
    import Standard_Library_Extensions_Test_Support
    import Testing

    #if Tagged
        import Tagged
    #endif

    private enum Level: Int, SQL.Query.Bindable, SQL.Query.Decodable, PostgreSQL.Declarable {
        case low = 1
    }

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live declarations` {
            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `a cast to each declared type is the type the server reports`() async throws {
                func type(of expression: some SQL.Query.Expression) async throws -> String {
                    try await Fixtures.value(of: SQL.Expression("CAST(pg_typeof(\(expression.fragment)) AS TEXT)", as: String.self))
                }
                let one = "1"
                #expect(try await type(of: one.cast(as: Int8.self)) == "smallint")
                #expect(try await type(of: one.cast(as: Int64.self)) == "bigint")
                #expect(try await type(of: one.cast(as: UInt8.self)) == "smallint")
                #expect(try await type(of: one.cast(as: UInt32.self)) == "bigint")
                #expect(try await type(of: one.cast(as: Level.self)) == "bigint")
                #expect(try await type(of: #"{"a": 1}"#.cast(as: PostgreSQL.JSON.Text.self)) == "jsonb")
                #expect(try await type(of: "cat".cast(as: PostgreSQL.Search.Query.self)) == "tsquery")
                #expect(try await type(of: "cat".cast(as: PostgreSQL.Search.Vector.self)) == "tsvector")
                #if Tagged
                    #expect(try await type(of: one.cast(as: Tagged<Level, Int64>.self)) == "bigint")
                #endif
            }

            @Test func `an optional value casts to an optional, and an integer to a double`() async throws {
                #expect(try await Fixtures.value(of: String?.none.cast(as: Int.self)) == nil)
                #expect(try await Fixtures.value(of: String?.some("7").cast(as: Int.self)) == 7)
                #expect(try await Fixtures.value(of: Int?.some(7).cast()) == 7.0)
            }

            @Test func `search and JSON values read back from the server`() async throws {
                #expect(try await Fixtures.value(of: "cat".cast(as: PostgreSQL.Search.Query.self)).text == "'cat'")
                let document = #"{"seats": 2}"#.cast(as: PostgreSQL.JSON.Text.self)
                #expect(try await Fixtures.value(of: document.decoded(as: [String: Int].self)) == ["seats": 2])
            }

            @Test func `an optional text is split, and its bits counted`() async throws {
                #expect(try await Fixtures.value(of: String?.some("a,-").split(separator: ",", null: "-")) == ["a", nil])
                #expect(try await Fixtures.value(of: String?.some("a,b").split(separator: ",")) == ["a", "b"])
                #expect(try await Fixtures.value(of: String?.some("ab").bitLength()) == 16)
            }

            @Test func `a regular expression takes its start, occurrence and flags`() async throws {
                let text = "Ab ab AB"
                #expect(try await Fixtures.value(of: text.regexpInstr("ab", start: 2, occurrence: 2, flags: "i")) == 7)
                #expect(try await Fixtures.value(of: text.regexpReplace("ab", "x", start: 2, occurrence: 1, flags: "i")) == "Ab x AB")
                #expect(try await Fixtures.value(of: text.regexpSubstr("ab", start: 2, occurrence: 2, flags: "i")) == "AB")
            }

            @Test func `an index over a column's text is named after table, column, configuration and method`() async throws {
                let index = Fixtures.Article.index(searching: \.title, configuration: .english)
                let names = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    try index.execute(connection)
                    return try connection.fetchAll("SELECT indexname FROM pg_indexes WHERE tablename = 'articles' ORDER BY 1") { row throws(ISO.`9075`.`3`.Error) in
                        try row.value(at: 0)
                    }
                }
                #expect(names.contains(.text("idx_articles_title_english_gin")))
            }
        }
    }
#endif
