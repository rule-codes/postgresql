#if Socket && !os(Windows)
    import Cardinal
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_Migrations
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import SQL_Migrations
    import Standard_Library_Extensions_Test_Support
    import Testing

    private struct Refusal: Swift.Error, Equatable {}

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live failures` {
            typealias Score = Fixtures.Score

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            func code(_ statements: ISO.`9075`.`2`.Fragment...) async -> PostgreSQL.Error.Code? {
                do throws(PostgreSQL.Error) {
                    try await database.write { connection throws(PostgreSQL.Error) in
                        for statement in statements {
                            do throws(ISO.`9075`.`3`.Error) {
                                _ = try connection.execute(statement)
                            } catch {
                                throw PostgreSQL.Error(error)
                            }
                        }
                    }
                    return nil
                } catch {
                    return error.code
                }
            }

            @Test func `each broken constraint and missing name has its code`() async {
                #expect(await code("CREATE TABLE p (id INT PRIMARY KEY)", "CREATE TABLE c (p INT REFERENCES p)", "INSERT INTO c VALUES (1)") == .violation.foreignKey)
                #expect(await code("CREATE TABLE n (v INT NOT NULL)", "INSERT INTO n VALUES (NULL)") == .violation.notNull)
                #expect(await code("CREATE TABLE k (v INT CHECK (v > 0))", "INSERT INTO k VALUES (0)") == .violation.check)
                #expect(await code("CREATE TABLE x (v INT4RANGE, EXCLUDE USING gist (v WITH &&))", "INSERT INTO x VALUES ('[1,3)'), ('[2,4)')") == .violation.exclusion)
                #expect(await code("SELECT * FROM nowhere") == .undefined.table)
                #expect(await code(#"SELECT nothing FROM "scores""#) == .undefined.column)
                #expect(await code("CREATE TABLE t (v INT)", "CREATE TABLE t (v INT)") == .duplicate.table)
            }

            @Test func `a body's own error comes out of every way to read and write`() async throws {
                let database = try database
                let refused = ISO.`9075`.`3`.Failure<Refusal>.body(Refusal())
                await #expect(throws: refused) { try await database.read { (_: borrowing PostgreSQL.Connection) throws(Refusal) -> Int in throw Refusal() } }
                await #expect(throws: refused) { try await database.write { (_: borrowing PostgreSQL.Connection) throws(Refusal) -> Int in throw Refusal() } }
                await #expect(throws: refused) {
                    try await database.write(isolation: .serializable) { (_: borrowing PostgreSQL.Connection) throws(Refusal) -> Int in throw Refusal() }
                }
                await #expect(throws: refused) {
                    try await database.write(transaction: .opened) { (_: borrowing PostgreSQL.Connection) throws(Refusal) -> Int in throw Refusal() }
                }
            }

            @Test func `a database error comes out as the error the body's signature names`() async throws {
                let database = try database
                await #expect(throws: PostgreSQL.Error.self) {
                    try await database.write(isolation: .serializable) { (_: borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> Int in
                        throw PostgreSQL.Error(kind: .value, message: "refused")
                    }
                }
                await #expect(throws: PostgreSQL.Error.self) {
                    try await database.write(transaction: .opened) { (_: borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> Int in
                        throw PostgreSQL.Error(kind: .value, message: "refused")
                    }
                }
                await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await database.write(transaction: .opened) { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Int in
                        _ = try connection.execute("SELECT * FROM nowhere")
                        return 0
                    }
                }
            }

            @Test func `a task cancelled in its body, and a commit the server refuses, roll back`() async throws {
                let database = try database
                let cancelled = Task {
                    try await database.write { (_: borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) in
                        unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                    }
                }
                let cancellation = await #expect(throws: PostgreSQL.Error.self) { try await cancelled.value }
                #expect(cancellation?.kind == .cancelled)
                _ = try await database.execute("CREATE TABLE later (v INT UNIQUE DEFERRABLE INITIALLY DEFERRED)")
                let refused = await #expect(throws: PostgreSQL.Error.self) {
                    try await database.write { (connection: borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) in
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("INSERT INTO later VALUES (1), (1)")
                        } catch {
                            throw PostgreSQL.Error(error)
                        }
                    }
                }
                #expect(refused?.code == .violation.unique)
            }

            @Test func `a notification of one's own and a copy from the client are both handled`() async throws {
                _ = try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                    _ = try connection.execute("LISTEN own")
                    _ = try connection.execute("NOTIFY own")
                    return 0
                }
                let refused = await #expect(throws: ISO.`9075`.`3`.Error.self) { try await database.execute(#"COPY "scores" FROM STDIN"#) }
                #expect("\(String(describing: refused))".contains("COPY FROM STDIN is not supported"), "\(String(describing: refused))")
                _ = try await database.execute("UNLISTEN own")
            }

            @Test func `rows of a table and of a pair of columns are read in batches`() async throws {
                _ = try await database.execute(#"INSERT INTO "scores" ("player", "points") VALUES ('a', 1), ('b', 2)"#)
                let read = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    var table = try Score.cursor(connection, batch: 1)
                    var players: [String] = []
                    while let score = try table.next() { players.append(score.player) }
                    var pairs = try Score.order(by: \.points).select { ($0.player, $0.points) }.cursor(connection, batch: 1)
                    var points: [Int] = []
                    while let pair = try pairs.next() { points.append(pair.1) }
                    return (players.sorted(), points)
                }
                #expect(read.0 == ["a", "b"])
                #expect(read.1 == [1, 2])
            }

            @Test func `an install over a search path that is not its own is refused, naming the path`() async throws {
                let schemas = PostgreSQL.Schemas([.init(try .init("members"), SQL.Migrator())])
                await #expect(throws: PostgreSQL.Schemas.Failure.self) { try await schemas.install(on: database) }
            }
        }
    }
#endif
