#if PostgresNIO && !os(Windows)
    import Foundation
    import ISO_9075_Call_Level_Interface
    import PostgreSQL
    import Testing

    /// Against a server on this machine that listens on a Unix-domain socket in the default directory, has a role
    /// named after the account the tests run as, and lets that account in without a password, as a server's `peer`
    /// or `trust` rule for local connections does.
    extension `Live Tests` {
        @Suite(
            .enabled(
                if: FileManager.default.fileExists(
                    atPath: PostgreSQL.Configuration.defaultSocketDirectory + "/.s.PGSQL.5432"
                ),
                "no server listens on a Unix-domain socket in the default directory"
            )
        )
        struct `Live Unix-domain socket` {
            @Test func `postgres:/// connects through the socket with no host, port or password`() async throws {
                let configuration = try PostgreSQL.Configuration(url: "postgres:///postgres")
                #expect(configuration.password == nil)
                let database = try PostgreSQL.Database(configuration: configuration)
                let rows: [[ISO.`9075`.Value]]
                do throws(ISO.`9075`.Error) {
                    rows = try await database.read { connection throws(ISO.`9075`.Error) in
                        try connection.fetchAll("SELECT inet_server_addr() IS NULL, current_user") {
                            row throws(ISO.`9075`.Error) -> [ISO.`9075`.Value] in [try row.value(at: 0), try row.value(at: 1)]
                        }
                    }
                } catch {
                    await database.close()
                    throw error
                }
                await database.close()
                // A connection over a Unix-domain socket has no server address.
                #expect(rows == [[.bool(true), .text(configuration.user)]])
            }
        }
    }
#endif
