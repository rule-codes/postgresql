#if Socket && !os(Windows)
    import Cardinal
    import Clock
    import Clock_Concurrency
    import ISO_9075_2
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    @testable import PostgreSQL_Migrations
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Migrations
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension PostgreSQL.Schemas {
        @Suite(.postgreSQL(setUp: []), .hang)
        struct Test {
            static func searching(_ schemas: PostgreSQL.Schemas) throws -> PostgreSQL.Database {
                var configuration = try PostgreSQL.Test.Database.database.configuration
                configuration.schemas = schemas.path
                configuration.poolSize = 2
                return try PostgreSQL.Database(configuration: configuration)
            }

            static func tables(of database: PostgreSQL.Database) async throws -> Set<String> {
                let values = try await database.read { connection in
                    try connection.fetchAll(
                        """
                        SELECT table_schema || '.' || table_name FROM information_schema.tables
                        WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
                        """
                    ) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
                return Set(values.compactMap { value in if case .text(let name) = value { name } else { nil } })
            }
        }
    }

    extension PostgreSQL.Schemas.Test {
        static func migrator(making table: String) -> SQL.Migrator<PostgreSQL.Database> {
            var migrator = SQL.Migrator<PostgreSQL.Database>()
            migrator.register("make \(table)") { connection throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute("CREATE TABLE \(quote: table) (\"id\" INTEGER PRIMARY KEY)")
            }
            return migrator
        }

        static var schemas: PostgreSQL.Schemas {
            get throws(PostgreSQL.Identifier.Error) {
                .init([.init(try .init("shelves"), migrator(making: "books")), .init(try .init("desk"), migrator(making: "loans"))])
            }
        }

        @Test func `a fresh database gets each member's tables in its own schema, and a second install changes nothing`() async throws {
            let schemas = try Self.schemas
            #expect(schemas.path.map(\.name) == ["shelves", "desk", "public"])
            let database = try Self.searching(schemas)
            try await schemas.install(on: database)
            let first = try await Self.tables(of: database)
            #expect(first == ["shelves.books", "shelves._sql_migrations", "desk.loans", "desk._sql_migrations"])
            _ = try await database.execute(#"SELECT * FROM "books""#)
            _ = try await database.execute(#"SELECT * FROM "loans""#)
            try await schemas.install(on: database)
            #expect(try await Self.tables(of: database) == first)
            await database.close()
        }

        @Test func `a member added later gets its schema, and the others keep their rows`() async throws {
            let earlier = PostgreSQL.Schemas([.init(try .init("shelves"), Self.migrator(making: "books"))])
            let first = try Self.searching(earlier)
            try await earlier.install(on: first)
            await first.close()
            let schemas = try Self.schemas
            let database = try Self.searching(schemas)
            _ = try await database.execute(#"INSERT INTO "shelves"."books" VALUES (1)"#)
            try await schemas.install(on: database)
            #expect(try await Self.tables(of: database).contains("desk.loans"))
            let rows = try await database.read { connection in
                try connection.fetchAll(#"SELECT CAST(count(*) AS TEXT) FROM "books""#) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
            }
            #expect(rows == [.text("1")])
            await database.close()
        }

        @Test func `connections that do not search the schemas are refused, and nothing is made`() async throws {
            let database = try PostgreSQL.Test.Database.database
            let before = try await Self.tables(of: database)
            await #expect(throws: PostgreSQL.Schemas.Failure.self) {
                try await Self.schemas.install(on: database)
            }
            #expect(try await Self.tables(of: database) == before)
        }

        @Test func `an install that fails in a later member leaves nothing of an earlier one`() async throws {
            var failing = SQL.Migrator<PostgreSQL.Database>()
            failing.register("fails") { connection throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute(#"CREATE TABLE "made" ("id" INTEGER PRIMARY KEY)"#)
                _ = try connection.execute(#"SELECT * FROM "no such table""#)
            }
            let schemas = PostgreSQL.Schemas([.init(try .init("shelves"), Self.migrator(making: "books")), .init(try .init("desk"), failing)])
            let database = try Self.searching(schemas)
            await #expect(throws: PostgreSQL.Schemas.Failure.self) {
                try await schemas.install(on: database)
            }
            #expect(try await Self.tables(of: database) == [])
            await database.close()
        }

        @Test func `an install the server rolls back for a deadlock is run again`() async throws {
            let raised = Atomic<Int>(0)
            var deadlocking = SQL.Migrator<PostgreSQL.Database>()
            deadlocking.register("deadlocks once") { connection throws(ISO.`9075`.`3`.Error) in
                guard raised.add(1, ordering: .relaxed).oldValue == 0 else { return }
                _ = try connection.execute(#"DO $$ BEGIN RAISE EXCEPTION 'deadlock' USING ERRCODE = 'deadlock_detected'; END $$"#)
            }
            let schemas = PostgreSQL.Schemas([.init(try .init("shelves"), deadlocking)])
            let database = try Self.searching(schemas)
            try await schemas.install(on: database)
            #expect(raised.load(ordering: .relaxed) == 2)
            await database.close()
        }

        @Test(arguments: [1, 3])
        func `an install gives up after its attempts, and when its wait is cancelled, with the server's error`(attempts: Int) async throws {
            let tried = Atomic<Int>(0)
            var deadlocking = SQL.Migrator<PostgreSQL.Database>()
            deadlocking.register("deadlocks always") { connection throws(ISO.`9075`.`3`.Error) in
                tried.add(1, ordering: .relaxed)
                _ = try connection.execute(#"DO $$ BEGIN RAISE EXCEPTION 'deadlock' USING ERRCODE = 'deadlock_detected'; END $$"#)
            }
            let schemas = PostgreSQL.Schemas([.init(try .init("shelves"), deadlocking)])
            let database = try Self.searching(schemas)
            let clock = Clock.Test()
            let installing = Task {
                try await schemas.install(on: database, attempts: Cardinal(UInt(attempts)), clock: clock)
            }
            if attempts > 1 {
                try await clock.asleep()
                installing.cancel()
            }
            let error = await #expect(throws: PostgreSQL.Schemas.Failure.self) {
                try await installing.value
            }
            guard case .database(let reason)? = error else {
                Issue.record("\(String(describing: error))")
                await database.close()
                return
            }
            #expect(reason.state?.rawValue == "40P01")
            #expect(error?.description == "\(reason)")
            #expect(tried.load(ordering: .relaxed) == 1)
            await database.close()
            let closed = await #expect(throws: PostgreSQL.Schemas.Failure.self) { try await schemas.install(on: database) }
            #expect(closed?.description.contains("the database is closed") == true)
        }

        @Test func `a row that is no text is refused where a name is read`() async throws {
            let database = try PostgreSQL.Test.Database.database
            await #expect(throws: ISO.`9075`.`3`.Error.self) {
                try await database.read { connection throws(ISO.`9075`.`3`.Error) in try PostgreSQL.Schemas.texts("SELECT 1", on: connection) }
            }
        }

        @Test func `two first installs at once both succeed, and each migration runs once`() async throws {
            let ran = Atomic<Int>(0)
            var slow = SQL.Migrator<PostgreSQL.Database>()
            slow.register("make books slowly") { connection throws(ISO.`9075`.`3`.Error) in
                ran.add(1, ordering: .relaxed)
                _ = try connection.execute("SELECT pg_sleep(0.5)")
                _ = try connection.execute(#"CREATE TABLE "books" ("id" INTEGER PRIMARY KEY)"#)
            }
            let schemas = PostgreSQL.Schemas([.init(try .init("shelves"), slow)])
            let one = try Self.searching(schemas)
            let other = try Self.searching(schemas)
            async let first: Void = schemas.install(on: one)
            async let second: Void = schemas.install(on: other)
            _ = try await (first, second)
            #expect(ran.load(ordering: .relaxed) == 1)
            #expect(try await Self.tables(of: one) == ["shelves.books", "shelves._sql_migrations"])
            await one.close()
            await other.close()
        }

        @Test func `a table name that two members hold is refused`() async throws {
            let schemas = PostgreSQL.Schemas([.init(try .init("shelves"), Self.migrator(making: "books")), .init(try .init("desk"), Self.migrator(making: "books"))])
            let database = try Self.searching(schemas)
            await #expect(throws: PostgreSQL.Schemas.Failure.shared(tables: ["books"])) {
                try await schemas.install(on: database)
            }
            #expect("\(PostgreSQL.Schemas.Failure.shared(tables: ["books"]))" == "two schemas hold a table named books in the one database")
            #expect("\(PostgreSQL.Schemas.Failure.path(found: "", wanted: ["shelves", "public"]))" == "the database's connections search nothing, not shelves, public")
            #expect(try await Self.tables(of: database) == [])
            await database.close()
        }

        @Test func `a member name over 63 bytes is refused, and one of 63 bytes is installed under its whole name`() async throws {
            let longest = String(repeating: "m", count: 63)
            let longer = longest + "n"
            #expect(throws: PostgreSQL.Identifier.Error.long(longer)) {
                PostgreSQL.Schemas.Member(try PostgreSQL.Identifier(longer), Self.migrator(making: "books"))
            }
            let schemas = PostgreSQL.Schemas([.init(try .init(longest), Self.migrator(making: "books"))])
            #expect(schemas.path.map(\.name) == [longest, "public"])
            let database = try Self.searching(schemas)
            try await schemas.install(on: database)
            #expect(try await Self.tables(of: database) == ["\(longest).books", "\(longest)._sql_migrations"])
            await database.close()
        }

        @Test(arguments: ["two words", "one,two", #"a "quoted" name"#, "Shelves"])
        func `a member whose name has to be quoted is installed under it`(name: String) async throws {
            let schemas = PostgreSQL.Schemas([.init(try .init(name), Self.migrator(making: "books"))])
            let database = try Self.searching(schemas)
            try await schemas.install(on: database)
            #expect(try await Self.tables(of: database) == ["\(name).books", "\(name)._sql_migrations"])
            await database.close()
        }

        @Test(arguments: [
            ("", [String]()),
            (#""a b","c,d","e""f",public"#, ["a b", "c,d", #"e"f"#, "public"]),
            (" Shelves ,\tÉtage,\"Desk\" ", ["shelves", "Étage", "Desk"]),
        ])
        func `a search path is read as the names PostgreSQL searches`(list: String, names: [String]) {
            #expect(PostgreSQL.Schemas.names(in: list) == names)
        }

        @Test(arguments: [#""open"#, "a,", ",a", "a b", #""a"b"#])
        func `a search path PostgreSQL cannot read names nothing`(list: String) {
            #expect(PostgreSQL.Schemas.names(in: list) == nil)
        }

        @Test func `two schemas opened over one pool each keep their own rows, at the same time`() async throws {
            let database = try PostgreSQL.Test.Database.database
            let one = try await database.opening(PostgreSQL.Identifier("one"), Self.migrator(making: "books"))
            let other = try await database.opening(PostgreSQL.Identifier("other"), Self.migrator(making: "books"))
            try await withThrowingTaskGroup { group in
                for number in 1...20 {
                    let (confined, id) = number.isMultiple(of: 2) ? (one, number) : (other, number)
                    group.addTask { _ = try await confined.execute(#"INSERT INTO "books" VALUES (\#(id))"#) }
                }
                try await group.waitForAll()
            }
            func ids(_ database: PostgreSQL.Database) async throws -> [ISO.`9075`.`2`.Value] {
                try await database.read { connection in
                    try connection.fetchAll(#"SELECT CAST("id" % 2 AS TEXT) FROM "books""#) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
            }
            #expect(try await ids(one) == .init(repeating: .text("0"), count: 10))
            #expect(try await ids(other) == .init(repeating: .text("1"), count: 10))
            await #expect(throws: (any Swift.Error).self) { _ = try await database.execute(#"SELECT * FROM "books""#) }
        }

        @Test func `opening a schema again keeps its rows, and a failed migration leaves no schema`() async throws {
            let database = try PostgreSQL.Test.Database.database
            let first = try await database.opening(PostgreSQL.Identifier("one"), Self.migrator(making: "books"))
            _ = try await first.execute(#"INSERT INTO "books" VALUES (1)"#)
            let again = try await database.opening(PostgreSQL.Identifier("one"), Self.migrator(making: "books"))
            let rows: [ISO.`9075`.`2`.Value] = try await again.read { connection in
                try connection.fetchAll(#"SELECT CAST(count(*) AS TEXT) FROM "books""#) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
            }
            #expect(rows == [.text("1")])
            var failing = SQL.Migrator<PostgreSQL.Database>()
            failing.register("fails") { connection throws(ISO.`9075`.`3`.Error) in _ = try connection.execute(#"SELECT * FROM "no such table""#) }
            await #expect(throws: ISO.`9075`.`3`.Error.self) { _ = try await database.opening(PostgreSQL.Identifier("failed"), failing) }
            #expect(try await Self.tables(of: database) == ["one.books", "one._sql_migrations"])
        }

        @Test func `a schema name that PostgreSQL would cut is refused, and the longest it keeps is made whole`() async throws {
            let longest = String(repeating: "a", count: 63)
            let longer = longest + "b"
            #expect(throws: PostgreSQL.Identifier.Error.long(longer)) { try PostgreSQL.Identifier(longer) }
            let database = try PostgreSQL.Test.Database.database
            _ = try await database.opening(PostgreSQL.Identifier(longest), Self.migrator(making: "books"))
            #expect(try await Self.tables(of: database) == ["\(longest).books", "\(longest)._sql_migrations"])
        }
    }
#endif
