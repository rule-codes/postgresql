#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL())
        struct `Live decoding` {
            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `a type whose binary form is no text is refused, not read as text`() async throws {
                await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.fetchAll("SELECT interval '1 day'") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                    }
                }
            }

            @Test func `the same value cast to text is read as its text`() async throws {
                let values = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll("SELECT CAST(interval '1 day' AS TEXT)") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                #expect(values == [.text("1 day")])
            }
        }
    }
#endif
