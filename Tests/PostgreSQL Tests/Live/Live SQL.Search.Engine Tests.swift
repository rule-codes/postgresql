#if Socket && !os(Windows)
    import ISO_9075_Call_Level_Interface
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Test_Support
    import Testing

    extension PostgreSQL.Database.Test.Integration {
        @Test(.timeLimit(.minutes(1))) func `PostgreSQL's full-text search keeps the search laws, as SQLite does`() async throws {
            let violations = try await Laws.search(
                of: PostgreSQL.Test.Database.database,
                engine: .postgresql(.english),
                create: #"CREATE TABLE "sql_search_laws" ("id" integer NOT NULL, "body" text NOT NULL)"#
            )
            #expect(violations == [])
        }
    }
#endif
