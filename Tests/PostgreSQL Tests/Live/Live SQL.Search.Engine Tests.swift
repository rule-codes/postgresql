#if Socket && !os(Windows)
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Test_Support
    import Testing

    extension PostgreSQL.Database.Test.Integration {
        @Test(.timeLimit(.minutes(1))) func `PostgreSQL's full-text search keeps the search laws, as SQLite does`() async throws {
            let violations = try await Laws.search(
                of: try PostgreSQL.Test.Database.database,
                engine: .postgresql(.english),
                create: #"CREATE TABLE "sql_search_laws" ("id" integer NOT NULL, "body" text NOT NULL)"#
            )
            #expect(violations == [])
        }

        @Test(.timeLimit(.minutes(1))) func `PostgreSQL's search index keeps the index laws, as SQLite does`() async throws {
            let violations = try await Laws.indexed(of: try PostgreSQL.Test.Database.database, engine: .postgresql(.english))
            #expect(violations == [])
        }

        @Test(.timeLimit(.minutes(3))) func `PostgreSQL answers a search among 8000 documents through its indexes`() async throws {
            let violations = try await Laws.prompt(
                of: try PostgreSQL.Test.Database.database,
                engine: .postgresql(.english),
                plan: .postgresql
            )
            #expect(violations == [])
        }

        @Test(.timeLimit(.minutes(3))) func `the search law finds a PostgreSQL search that lost its index`() async throws {
            let violations = try await Laws.prompt(
                of: try PostgreSQL.Test.Database.database,
                engine: .postgresql(.english),
                plan: .postgresql,
                after: [#"DROP INDEX "sql_search_prompt_laws_stems""#]
            )
            #expect(violations != [])
        }
    }
#endif
