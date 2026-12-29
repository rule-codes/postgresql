#if Socket && os(Linux)
    import Cardinal
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_Fill
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import Testing

    @Suite(
        .postgreSQL(
            setUp: [
                #"CREATE TABLE "owners" ("id" INTEGER PRIMARY KEY, "name" TEXT NOT NULL)"#,
                #"CREATE TABLE "lists" ("id" INTEGER PRIMARY KEY, "owner" INTEGER NOT NULL REFERENCES "owners", "tenant" TEXT NOT NULL)"#,
                #"INSERT INTO "owners" ("id", "name") VALUES (-1, 'before')"#,
            ]
        )
    )
    struct `Live Fill Growth Tests` {
        static func count(_ condition: ISO.`9075`.`2`.Fragment, on database: PostgreSQL.Database) async -> Int {
            do throws(ISO.`9075`.`3`.Error) {
                let rows = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll("SELECT CAST(count(*) AS TEXT) FROM \(condition)") { row throws(ISO.`9075`.`3`.Error) in
                        try row.value(at: 0)
                    }
                }
                guard case .text(let count)? = rows.first else { return -1 }
                return Int(count) ?? -1
            } catch {
                return -1
            }
        }

        @Test func `each request is measured at the size and at twice it, over an emptied database`() async throws {
            let database = try PostgreSQL.Test.Database.database
            let growth = PostgreSQL.Fill.Growth(target: "Server", size: 8, columns: [.init(name: "tenant", value: "first"), .init(name: "tenant", value: "t")])
            var seen: [Int] = []
            let lines = try await growth.lines(
                on: database,
                unmeasured: [.init(name: "tool write", reason: "it writes")]
            ) {
                [
                    .init(name: "GET /lists") {
                        let rows = await Self.count(#""lists" WHERE "tenant" = 't'"#, on: database)
                        seen.append(rows)
                        return .init(bytes: Cardinal(UInt(max(rows, 0))))
                    },
                    .init(name: "GET /gone") { .init(bytes: 0, refusal: "it answers with status 404") },
                ]
            }
            #expect(seen == [8, 8, 16, 16])
            #expect(await Self.count(#""owners" WHERE "name" = 'before'"#, on: database) == 0)
            let written = lines.split(separator: "\n").map(String.init)
            #expect(written.count == 3)
            #expect(written.first == #"{"target":"Server","unmeasured":"GET /gone","reason":"it answers with status 404"}"#)
            #expect(written.dropFirst().first?.hasPrefix(#"{"target":"Server","growth":"GET /lists","size":8,"small":"#) == true)
            #expect(written.last == #"{"target":"Server","unmeasured":"tool write","reason":"it writes"}"#)
        }
    }
#endif
