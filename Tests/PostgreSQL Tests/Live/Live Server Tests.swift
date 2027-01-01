#if Socket && !os(Windows)
    import Foundation
    import ISO_9075_2
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(
            .hang,
            .enabled(
                if: ProcessInfo.processInfo.environment["POSTGRES_FSYNC"] != nil,
                "POSTGRES_FSYNC states no setting of the server to check"
            )
        )
        struct `Live server` {}
    }

    extension `Live Tests`.`Live server` {
        @Test(.postgreSQL()) func `the server waits for the disk as the run states`() async throws {
            let stated = try #require(ProcessInfo.processInfo.environment["POSTGRES_FSYNC"])
            let settings = try await PostgreSQL.Test.Database.database.read { connection in
                try connection.fetchAll("SHOW fsync") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
            }
            #expect(settings == [.text(stated)])
        }
    }
#endif
