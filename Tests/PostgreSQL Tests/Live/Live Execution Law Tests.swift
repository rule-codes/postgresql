#if Socket && !os(Windows)
    import ISO_9075_Call_Level_Interface
    import ISO_9075_Information_Schema
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL_Test_Support
    import Testing

    extension PostgreSQL.Database {
        @Suite struct Test {
            @Suite(.timeLimit(.minutes(1)), .postgreSQL(configuration: .test, setUp: []))
            struct Integration {}
        }
    }

    extension PostgreSQL.Database.Test.Integration {
        @Test func `swift-sql's statements run on PostgreSQL as the laws expect`() async throws {
            #expect(try await Laws.violations(of: PostgreSQL.Test.Database.database) == [])
        }

        @Test func `PostgreSQL emits one observation per executed statement`() async throws {
            let violations = try await Laws.violations(observing: PostgreSQL.Test.Database.database)
            #expect(violations == [], "\(violations)")
        }

        @Test func `PostgreSQL reads a schema as the Information Schema describes it, as SQLite does`() async throws {
            let database = PostgreSQL.Test.Database.database
            for statement in Laws.describing { _ = try await database.execute(statement) }
            #expect(Laws.violations(of: try await database.schema(), snapshot: Laws.described) == [])
        }

        @Test func `a citext column reads as text, the kind of the text it holds`() async throws {
            let database = PostgreSQL.Test.Database.database
            _ = try await database.execute("CREATE EXTENSION IF NOT EXISTS citext")
            _ = try await database.execute(#"CREATE TABLE "caseless" ("email" citext NOT NULL)"#)
            let table = try await database.schema().tables.first { $0.name == "caseless" }
            #expect(table?.columns == [ISO.`9075`.Schema.Column(name: "email", kind: .text, nullable: false)])
        }
    }
#endif
