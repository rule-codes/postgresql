#if Socket && !os(Windows)
    import Foundation
    import IETF_RFC_3986
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(
            .hang,
            .enabled(
                if: FileManager.default.fileExists(
                    atPath: "\(PostgreSQL.Configuration.defaultSocketDirectory)/.s.PGSQL.5432"
                ),
                "no server listens on a Unix-domain socket in the default directory"
            )
        )
        struct `Live Unix-domain socket` {
            @Test func `postgres:/// connects through the socket with no host, port or password`() async throws {
                let configuration = try PostgreSQL.Configuration(IETF.RFC.`3986`.URI("postgres:///postgres"))
                #expect(configuration.password == nil)
                let database = try PostgreSQL.Database(configuration: configuration)
                let rows: [[ISO.`9075`.`2`.Value]]
                do throws(ISO.`9075`.`3`.Error) {
                    rows = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.fetchAll("SELECT inet_server_addr() IS NULL, current_user") {
                            row throws(ISO.`9075`.`3`.Error) -> [ISO.`9075`.`2`.Value] in [try row.value(at: 0), try row.value(at: 1)]
                        }
                    }
                } catch {
                    await database.close()
                    throw error
                }
                await database.close()
                #expect(rows == [[.bool(true), .text(configuration.user)]])
            }
        }
    }
#endif
