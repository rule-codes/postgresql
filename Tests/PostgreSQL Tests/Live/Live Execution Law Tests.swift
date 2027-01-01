#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_11
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import SQL_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension PostgreSQL.Database {
        @Suite struct Test {
            @Suite(.hang, .postgreSQL(setUp: []))
            struct Integration {}
        }
    }

    @Table("seats")
    private struct Seat {
        let id: Int
    }

    extension PostgreSQL.Database.Test.Integration {
        @Test func `PostgreSQL holds the rows of a held select, and only in a write`() async throws {
            let database = try PostgreSQL.Test.Database.database
            _ = try await database.execute(#"CREATE TABLE "seats" ("id" INTEGER PRIMARY KEY)"#)
            _ = try await database.execute(#"INSERT INTO "seats" ("id") VALUES (1), (2)"#)
            let holds: ISO.`9075`.`2`.Fragment = #"SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND mode = 'RowShareLock' AND relation = '"seats"'::regclass"#
            let locks = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                let before = try connection.fetchOne(holds) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                _ = try Seat.where { $0.id.eq(1) }.held().fetch.all(connection)
                let after = try connection.fetchOne(holds) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                return [before, after]
            }
            #expect(locks == [.int(0), .int(1)])
            await #expect(throws: ISO.`9075`.`3`.Error.self) {
                try await database.read { connection throws(ISO.`9075`.`3`.Error) in try Seat.all.held().fetch.all(connection).count }
            }
        }

        @Test func `swift-sql's statements run on PostgreSQL as the laws expect`() async throws {
            #expect(try await Laws.violations(of: try PostgreSQL.Test.Database.database) == [])
        }

        @Test func `a migrator installs on PostgreSQL twice as once`() async throws {
            var migrator = SQL.Migrator<PostgreSQL.Database>()
            migrator.register("notes") { connection throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute(#"CREATE TABLE "notes" ("id" INTEGER PRIMARY KEY)"#)
            }
            migrator.register("titles") { connection throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute(#"ALTER TABLE "notes" ADD COLUMN "title" TEXT"#)
            }
            let violations = try await Laws.violations(installing: migrator, on: try PostgreSQL.Test.Database.database) { database throws(ISO.`9075`.`3`.Error) in
                try await database.schema()
            }
            #expect(violations == [], "\(violations)")
        }

        @Test func `PostgreSQL emits one observation per executed statement`() async throws {
            let violations = try await Laws.violations(observing: PostgreSQL.Test.Database.database)
            #expect(violations == [], "\(violations)")
        }

        @Test func `PostgreSQL reads a schema as the Information Schema describes it, as SQLite does`() async throws {
            let database = try PostgreSQL.Test.Database.database
            for statement in Laws.describing { _ = try await database.execute(statement) }
            #expect(Laws.violations(of: try await database.schema(), snapshot: Laws.described) == [])
        }

        @Test func `a citext column reads as text, the kind of the text it holds`() async throws {
            let database = try PostgreSQL.Test.Database.database
            _ = try await database.execute("CREATE EXTENSION IF NOT EXISTS citext")
            _ = try await database.execute(#"CREATE TABLE "caseless" ("email" citext NOT NULL)"#)
            let table = try await database.schema().tables.first { $0.name == "caseless" }
            #expect(table?.columns == [ISO.`9075`.`11`.Schema.Column(name: "email", kind: .text, nullable: false)])
        }
    }
#endif
