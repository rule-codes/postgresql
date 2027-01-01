#if Socket && !os(Windows)
    import IETF_RFC_3986
    import ISO_9075_3
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: [#"CREATE TABLE "keys" ("key" TEXT PRIMARY KEY)"#]))
        struct `Live errors` {
            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            struct Refusal: Swift.Error, Equatable {}

            @Test func `a unique violation reaches the caller with SQLSTATE 23505`() async throws {
                _ = try await database.execute(#"INSERT INTO "keys" VALUES ('taken')"#)
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await database.write { connection throws(PostgreSQL.Error) in
                        try connection.failing { connection throws(ISO.`9075`.`3`.Error) in
                            _ = try connection.execute(#"INSERT INTO "keys" VALUES ('new')"#)
                            _ = try connection.execute(#"INSERT INTO "keys" VALUES ('taken')"#)
                        }
                    }
                }
                #expect(error?.kind == .server)
                #expect(error?.code == .violation.unique)
                #expect(error?.code?.rawValue == "23505")
                #expect(error?.code?.class == "23")
                #expect(error?.detail?.contains("taken") == true)
                #expect(error?.statement == #"INSERT INTO "keys" VALUES ('taken')"#)
                let keys = try await database.read { connection in
                    try connection.fetchAll(#"SELECT "key" FROM "keys" ORDER BY "key""#) { row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0) }
                }
                #expect(keys == [.text("taken")], "the failed write rolled back")
            }

            @Test func `the call-level interface carries the server's SQLSTATE as its diagnostic's state`() async throws {
                _ = try await database.execute(#"INSERT INTO "keys" VALUES ('twice') ON CONFLICT DO NOTHING"#)
                let error = await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        _ = try connection.execute(#"INSERT INTO "keys" VALUES ('twice')"#)
                    }
                }
                guard case .diagnostic(let diagnostic)? = error else {
                    Issue.record("expected a diagnostic, got \(String(describing: error))")
                    return
                }
                #expect(diagnostic.state.rawValue == "23505")
                #expect(diagnostic.state.class == ISO.`9075`.`3`.Diagnostic.State.integrityConstraintViolation.class)
            }

            @Test func `an error of the caller's own comes out unchanged`() async throws {
                await #expect(throws: ISO.`9075`.`3`.Failure<Refusal>.body(Refusal())) {
                    try await database.write { connection throws(Refusal) in
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute(#"INSERT INTO "keys" VALUES ('refused')"#)
                        } catch {
                            Issue.record(error)
                        }
                        throw Refusal()
                    }
                }
                let count = try await database.read { connection in
                    try connection.fetchAll(#"SELECT count(*) FROM "keys" WHERE "key" = 'refused'"#) { row throws(ISO.`9075`.`3`.Error) -> ISO.`9075`.`2`.Value in try row.value(at: 0) }
                }
                #expect(count == [.int(0)])
            }

            @Test func `a syntax error has its own code`() async throws {
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await database.read { connection throws(PostgreSQL.Error) in _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELEC 1") } }
                }
                #expect(error?.code == .syntax)
            }

            @Test func `a database that does not exist refuses the connection`() async throws {
                var configuration = try PostgreSQL.Configuration.test
                configuration.database = "swift_postgresql_no_such_database"
                let missing = try PostgreSQL.Database(configuration: configuration)
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await missing.read { connection throws(PostgreSQL.Error) in _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT 1") } }
                }
                #expect(error?.kind == .connect)
                #expect(error?.code == .invalid.catalog)
                await missing.close()
            }

            @Test(.enabled(if: try PostgreSQL.Configuration.test.password != nil, "the server checks passwords only when one is set"))
            func `a wrong password is an authentication error`() async throws {
                var configuration = try PostgreSQL.Configuration.test
                configuration.password = "not the password"
                let refused = try PostgreSQL.Database(configuration: configuration)
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await refused.read { connection throws(PostgreSQL.Error) in _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT 1") } }
                }
                #expect(error?.kind == .authentication)
                #expect(error?.code == .invalid.password)
                await refused.close()
            }

            @Test func `nothing listening is a connect error`() async throws {
                var configuration = try PostgreSQL.Configuration.test
                configuration.host = try PostgreSQL.Configuration.Host("127.0.0.1")
                configuration.port = 1
                configuration.tls = .disabled
                configuration.timeout.acquire = .seconds(20)
                let unreachable = try PostgreSQL.Database(configuration: configuration)
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await unreachable.read { connection throws(PostgreSQL.Error) in _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT 1") } }
                }
                #expect(error?.kind == .connect)
                await unreachable.close()
            }

            @Test func `a closed database refuses work`() async throws {
                let closing = try PostgreSQL.Database(configuration: .test)
                await closing.close()
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await closing.read { connection throws(PostgreSQL.Error) in _ = try connection.failing { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT 1") } }
                }
                #expect(error?.kind == .closed)
            }
        }
    }
#endif
