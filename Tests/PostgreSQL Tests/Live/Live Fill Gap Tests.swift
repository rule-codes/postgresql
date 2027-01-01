#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_Fill
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Migrations
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Suite(.postgreSQL(), .hang)
    struct `Live Fill Gap Tests` {
        static func fill(
            size: Cardinal = 4,
            pins: [PostgreSQL.Fill.Pin] = [],
            _ statements: ISO.`9075`.`2`.Fragment...
        ) async throws -> (rows: [String: Cardinal], gaps: [String]) {
            let database = try PostgreSQL.Test.Database.database
            for statement in statements { _ = try await database.execute(statement) }
            let report = try await PostgreSQL.Fill(size: size, pins: pins).run(on: database)
            return (report.rows, report.gaps.map(\.description))
        }

        static func texts(_ statement: ISO.`9075`.`2`.Fragment) async throws -> [ISO.`9075`.`2`.Value] {
            try await PostgreSQL.Test.Database.database.read { connection in
                try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
            }
        }

        @Test func `a row holds its number in each type`() async throws {
            let filled = try await Self.fill(
                size: 300,
                #"CREATE TYPE "colour" AS ENUM ('red', 'green')"#,
                """
                CREATE TABLE "kinds" ("id" INTEGER PRIMARY KEY, "day" DATE, "clock" TIME, "lapse" INTERVAL, "words" TSVECTOR, "host" INET,
                    "cut" VARCHAR(2), "text" TEXT, "flag" BOOLEAN, "detail" JSONB, "raw" BYTEA, "made" TIMESTAMP, "key" UUID,
                    "list" INTEGER[], "colour" "colour", "part" DOUBLE PRECISION)
                """
            )
            #expect(filled.gaps == [])
            let row = try await Self.texts(
                """
                SELECT concat_ws('|', "day", "clock", "lapse", "words", "host", "cut", "text", "flag", "detail", "raw", "made", "key", "list",
                    "colour", "part") FROM "kinds" WHERE "id" = 300
                """
            )
            #expect(
                row == [
                    .text(
                        "2000-10-27|00:05:00|00:05:00|'12c'|10.0.1.44|2c|12c|f|{\"row\": 300}|\\x000000000000012c|2000-01-01 00:05:00"
                            + "|00000000-0000-4000-8000-00000000012c|{}|green|300"
                    )
                ]
            )
        }

        @Test func `a column of a type without a value is left out, or refuses its table`() async throws {
            let filled = try await Self.fill(
                #"CREATE TABLE "defaulted" ("id" INTEGER PRIMARY KEY, "of" POINT NOT NULL DEFAULT '(0,0)')"#,
                #"CREATE TABLE "empty" ("id" INTEGER PRIMARY KEY, "of" POINT)"#,
                #"CREATE TABLE "refused" ("id" INTEGER PRIMARY KEY, "of" POINT NOT NULL)"#
            )
            #expect(filled.rows == ["public.defaulted": 4, "public.empty": 4])
            #expect(
                filled.gaps == [
                    "public.defaulted.of: left to its default: no value for the type point",
                    "public.empty.of: left null: no value for the type point",
                    "public.refused: no value for the type point of its column of",
                ]
            )
        }

        @Test func `a key with fewer values than the size says how many rows it holds`() async throws {
            let filled = try await Self.fill(#"CREATE TABLE "two" ("flag" BOOLEAN PRIMARY KEY)"#)
            #expect(filled.rows == ["public.two": 2])
            #expect(filled.gaps == ["public.two: holds 2 of 4 rows: its unique constraints refuse the others"])
        }

        @Test func `a parent outside the searched schemas has no rows to name`() async throws {
            let filled = try await Self.fill(
                #"CREATE SCHEMA "other""#,
                #"CREATE TABLE "other"."owners" ("id" INTEGER PRIMARY KEY)"#,
                #"CREATE TABLE "bound" ("id" INTEGER PRIMARY KEY, "owner" INTEGER NOT NULL REFERENCES "other"."owners")"#,
                #"CREATE TABLE "loose" ("id" INTEGER PRIMARY KEY, "owner" INTEGER REFERENCES "other"."owners")"#
            )
            #expect(filled.rows == ["public.loose": 4])
            #expect(
                filled.gaps == [
                    "public.bound: no value for the type integer of its column owner",
                    "public.loose.owner: left null: its parent a table outside the searched schemas has no rows",
                ]
            )
        }

        @Test func `the migrator's own table is not filled`() async throws {
            let record = SQL.Migrator<PostgreSQL.Database>.defaultTable.name
            let filled = try await Self.fill(
                #"CREATE TABLE \#(quote: record) ("name" TEXT PRIMARY KEY)"#,
                #"CREATE TABLE "filled" ("id" INTEGER PRIMARY KEY)"#
            )
            #expect(filled.rows == ["public.filled": 4])
        }

        @Test func `a unique key to the same table makes a chain`() async throws {
            let filled = try await Self.fill(#"CREATE TABLE "chain" ("id" INTEGER PRIMARY KEY, "before" INTEGER UNIQUE REFERENCES "chain")"#)
            #expect(filled.gaps == [])
            #expect(try await Self.texts(#"SELECT concat_ws('-', "before", "id") FROM "chain" ORDER BY "id""#) == [.text("1"), .text("1-2"), .text("2-3"), .text("3-4")])
        }

        @Test func `a pinned key holds its value once, beside a parent`() async throws {
            let filled = try await Self.fill(
                pins: [.init(table: "held", column: "id", value: "7")],
                #"CREATE TABLE "owners" ("id" INTEGER PRIMARY KEY)"#,
                #"CREATE TABLE "held" ("id" INTEGER PRIMARY KEY, "owner" INTEGER NOT NULL REFERENCES "owners")"#
            )
            #expect(filled.gaps == [])
            #expect(try await Self.texts(#"SELECT concat_ws('-', "owner", "id") FROM "held" ORDER BY "id""#) == [.text("1-2"), .text("1-3"), .text("1-4"), .text("1-7")])
        }

        @Test func `a key of two parents pairs one of the first with each of the second`() async throws {
            let filled = try await Self.fill(
                #"CREATE TABLE "owners" ("id" INTEGER PRIMARY KEY)"#,
                #"CREATE TABLE "tags" ("id" INTEGER PRIMARY KEY)"#,
                """
                CREATE TABLE "tagged" ("owner" INTEGER REFERENCES "owners", "tag" INTEGER REFERENCES "tags", PRIMARY KEY ("owner", "tag"))
                """
            )
            #expect(filled.gaps == [])
            #expect(filled.rows["public.tagged"] == 4)
            let pairs = try await Self.texts(#"SELECT concat_ws('-', "owner", "tag") FROM "tagged" ORDER BY "tag""#)
            #expect(pairs == [.text("1-1"), .text("1-2"), .text("1-3"), .text("1-4")])
        }

        @Test func `a cycle whose only key is on the cycle is left null`() async throws {
            let filled = try await Self.fill(
                #"CREATE TABLE "first" ("id" INTEGER PRIMARY KEY, "second" INTEGER)"#,
                #"CREATE TABLE "second" ("first" INTEGER UNIQUE REFERENCES "first", "note" TEXT)"#,
                #"ALTER TABLE "first" ADD FOREIGN KEY ("second") REFERENCES "second" ("first")"#,
                #"INSERT INTO "first" VALUES (1, NULL)"#,
                #"INSERT INTO "second" VALUES (1, 'before')"#
            )
            #expect(filled.rows == ["public.first": 4, "public.second": 5])
            #expect(filled.gaps == ["public.second.first: left null: on a cycle of foreign keys, and no unique key finds the table's rows"])
        }

        @Test func `a cycle that a check refuses to close is left null, with the server's reason`() async throws {
            let filled = try await Self.fill(
                #"CREATE TABLE "first" ("id" INTEGER PRIMARY KEY, "second" INTEGER CHECK ("second" < 0))"#,
                #"CREATE TABLE "second" ("id" INTEGER PRIMARY KEY, "first" INTEGER NOT NULL REFERENCES "first")"#,
                #"ALTER TABLE "first" ADD FOREIGN KEY ("second") REFERENCES "second""#
            )
            #expect(filled.rows == ["public.first": 4, "public.second": 4])
            #expect(filled.gaps.count == 1)
            #expect(filled.gaps.first?.hasPrefix("public.first.second: left null: ") == true)
            #expect(filled.gaps.first?.contains("first_second_check") == true)
        }

        @Test func `a sequence that ends below the size is a gap of its filled table`() async throws {
            let filled = try await Self.fill(
                #"CREATE SEQUENCE "short" MAXVALUE 2"#,
                #"CREATE TABLE "numbered" ("id" INTEGER PRIMARY KEY DEFAULT nextval('short'))"#,
                #"ALTER SEQUENCE "short" OWNED BY "numbered"."id""#
            )
            #expect(filled.rows == ["public.numbered": 4])
            #expect(filled.gaps.count == 1)
            #expect(filled.gaps.first?.hasPrefix("public.numbered: filled, but its sequences were not moved: ") == true)
        }

        #if os(Linux)
            @Test func `a request that the larger store does not make is unmeasured, and a store without tables is no error`() async throws {
                var rounds = 0
                let lines = try await PostgreSQL.Fill.Growth(target: "Server", size: 1).lines(on: PostgreSQL.Test.Database.database) {
                    rounds += 1
                    return rounds == 1 ? [.init(name: "GET /once") { .init(bytes: 0) }] : []
                }
                #expect(lines == #"{"target":"Server","unmeasured":"GET /once","reason":"not made with the larger store"}"# + "\n")
            }

            @Test func `a gap of the store does not stop the measurement`() async throws {
                _ = try await PostgreSQL.Test.Database.database.execute(#"CREATE TABLE "two" ("flag" BOOLEAN PRIMARY KEY)"#)
                var notes: [String] = []
                let lines = try await PostgreSQL.Fill.Growth(target: "Server", size: 4).lines(
                    on: PostgreSQL.Test.Database.database,
                    requests: { [.init(name: "GET /") { .init(bytes: 7) }] },
                    note: { notes.append($0) }
                )
                #expect(
                    notes == [
                        "fill 4: public.two: holds 2 of 4 rows: its unique constraints refuse the others",
                        "request 4: GET /: answer of 7 bytes",
                        "fill 8: public.two: holds 2 of 8 rows: its unique constraints refuse the others",
                        "request 8: GET /: answer of 7 bytes",
                    ]
                )
                #expect(lines.hasPrefix(#"{"target":"Server","growth":"GET /","size":4,"#))
            }
        #endif
    }
#endif
