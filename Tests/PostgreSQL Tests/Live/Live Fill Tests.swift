#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_Fill
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension PostgreSQL.Fill {
        @Suite(
            .postgreSQL(
                setUp: [
                    #"CREATE TYPE "colour" AS ENUM ('red', 'green')"#,
                    #"CREATE TABLE "owners" ("id" UUID PRIMARY KEY, "email" VARCHAR(12) NOT NULL UNIQUE, "made" TIMESTAMPTZ NOT NULL)"#,
                    """
                    CREATE TABLE "lists" ("id" BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                        "owner" UUID NOT NULL REFERENCES "owners", "slug" TEXT NOT NULL UNIQUE, "colour" "colour" NOT NULL,
                        "open" BOOLEAN NOT NULL, "parent" BIGINT REFERENCES "lists")
                    """,
                    """
                    CREATE TABLE "items" ("id" SERIAL PRIMARY KEY, "list" BIGINT NOT NULL REFERENCES "lists",
                        "title" TEXT NOT NULL, "tags" TEXT[] NOT NULL, "detail" JSONB, UNIQUE ("list", "title"))
                    """,
                    #"CREATE TABLE "profiles" ("owner" UUID PRIMARY KEY REFERENCES "owners", "note" BYTEA)"#,
                    #"CREATE TABLE "refused" ("id" INTEGER PRIMARY KEY CHECK ("id" < 0))"#,
                    #"CREATE TABLE "below" ("id" INTEGER PRIMARY KEY, "of" INTEGER NOT NULL REFERENCES "refused")"#,
                ]
            ),
            .hang
        )
        struct Test {
            static let owner = "11111111-2222-4333-8444-555555555555"

            static func fill(_ size: Cardinal) async throws -> PostgreSQL.Fill.Report {
                let fill = PostgreSQL.Fill(size: size, pins: [.init(table: "owners", column: "id", value: owner)])
                return try await fill.run(on: try PostgreSQL.Test.Database.database)
            }

            static func count(_ condition: ISO.`9075`.`2`.Fragment) async throws -> String {
                let rows = try await PostgreSQL.Test.Database.database.read { connection in
                    try connection.fetchAll("SELECT CAST(count(*) AS TEXT) FROM \(condition)") { row throws(ISO.`9075`.`3`.Error) in
                        try row.value(at: 0)
                    }
                }
                guard case .text(let count)? = rows.first else { return "" }
                return count
            }

            @Test(arguments: [1024, 2048] as [Cardinal])
            func `each table holds the size, under the pinned owner, and a refused one is named`(size: Cardinal) async throws {
                let report = try await Self.fill(size)
                let filled = ["public.owners", "public.lists", "public.items", "public.profiles"]
                #expect(report.rows.filter { filled.contains($0.key) } == Dictionary(uniqueKeysWithValues: filled.map { ($0, size) }))
                #expect(report.gaps.map(\.table).sorted() == ["public.below", "public.refused"])
                #expect(try await Self.count(#""lists" WHERE "owner" = '11111111-2222-4333-8444-555555555555'"#) == "\(size)")
                #expect(try await Self.count(#""items" WHERE "list" = 1"#) == "\(size)")
                #expect(try await Self.count(#""profiles" WHERE "owner" IS NOT NULL"#) == "\(size)")
                #expect(try await Self.count(#""lists" WHERE "parent" IS NULL"#) == "1")
            }

            @Test func `a second fill to twice the size adds the rows, and an insert after it finds a free number`() async throws {
                _ = try await Self.fill(8)
                let report = try await Self.fill(16)
                #expect(report.rows["public.items"] == 16)
                _ = try await PostgreSQL.Test.Database.database.execute(
                    #"INSERT INTO "items" ("list", "title", "tags") VALUES (1, 'next', '{}')"#
                )
                #expect(try await Self.count(#""items""#) == "17")
            }

            @Test func `a cycle of two tables is filled where one key may be null`() async throws {
                let database = try PostgreSQL.Test.Database.database
                _ = try await database.execute(#"CREATE TABLE "first" ("id" INTEGER PRIMARY KEY, "second" INTEGER)"#)
                _ = try await database.execute(#"CREATE TABLE "second" ("id" INTEGER PRIMARY KEY, "first" INTEGER NOT NULL REFERENCES "first")"#)
                _ = try await database.execute(#"ALTER TABLE "first" ADD FOREIGN KEY ("second") REFERENCES "second""#)
                let report = try await Self.fill(32)
                #expect(report.rows["public.first"] == 32)
                #expect(report.rows["public.second"] == 32)
                #expect(try await Self.count(#""first" WHERE "second" IS NULL"#) == "0")
            }

            @Test func `of two pins of one column the last is the value`() async throws {
                let pins = [PostgreSQL.Fill.Pin(table: "owners", column: "id", value: "nothing"), .init(table: "owners", column: "id", value: Self.owner)]
                _ = try await PostgreSQL.Fill(size: 2, pins: pins).run(on: try PostgreSQL.Test.Database.database)
                #expect(try await Self.count(#""lists" WHERE "owner" = '11111111-2222-4333-8444-555555555555'"#) == "2")
            }

            @Test func `a key that may be null is left null where its parent has no rows, on a cycle too`() async throws {
                let database = try PostgreSQL.Test.Database.database
                _ = try await database.execute(#"CREATE TABLE "beside" ("id" INTEGER PRIMARY KEY, "of" INTEGER REFERENCES "refused")"#)
                _ = try await database.execute(#"CREATE TABLE "first" ("id" INTEGER PRIMARY KEY, "second" INTEGER)"#)
                _ = try await database.execute(
                    #"CREATE TABLE "second" ("id" INTEGER PRIMARY KEY CHECK ("id" < 0), "first" INTEGER NOT NULL REFERENCES "first")"#
                )
                _ = try await database.execute(#"ALTER TABLE "first" ADD FOREIGN KEY ("second") REFERENCES "second""#)
                let report = try await Self.fill(4)
                #expect(report.rows["public.beside"] == 4)
                #expect(report.rows["public.first"] == 4)
                let gaps = report.gaps.map(\.description)
                #expect(gaps.contains("public.beside.of: left null: its parent public.refused has no rows"))
                #expect(gaps.contains("public.first.second: left null: a table of its cycle of foreign keys has no rows"))
            }

            @Test func `a pin that names no column is a gap`() async throws {
                let fill = PostgreSQL.Fill(size: 2, pins: [.init(table: "owners", column: "nothing", value: "x")])
                let report = try await fill.run(on: try PostgreSQL.Test.Database.database)
                #expect(report.gaps.contains { $0.description == "owners.nothing: a pin names no such column" })
            }
        }
    }
#endif
