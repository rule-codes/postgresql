import IETF_RFC_9562
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing
import Time

extension `UUID Tests` {
    @Suite struct `UUID functions` {
        @Test func `generation functions`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.UUID.random().fragment).sql == "gen_random_uuid()")
            #expect(try PostgreSQL().render(PostgreSQL.UUID.v4().fragment).sql == "uuidv4()")
            #expect(try PostgreSQL().render(PostgreSQL.UUID.v7().fragment).sql == "uuidv7()")
        }

        @Test func `v7 inlines the shift as an escaped interval literal`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.UUID.v7(shift: "-1 hour").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: "uuidv7('-1 hour'::interval)",
                        values: []
                    )
            )
            #expect(try PostgreSQL().render(PostgreSQL.UUID.v7(shift: "1' day").fragment).sql == "uuidv7('1'' day'::interval)")
        }

        @Test func `extraction from a UUID column`() throws {
            let version: some SQL.Query.Expression<Int?> = Fixtures.User.columns.id.extractVersion()
            let timestamp: some SQL.Query.Expression<Time.Instant?> = Fixtures.User.columns.id.extractTimestamp()
            #expect(try PostgreSQL().render(version.fragment).sql == #"uuid_extract_version("users"."id")"#)
            #expect(try PostgreSQL().render(timestamp.fragment).sql == #"uuid_extract_timestamp("users"."id")"#)
        }

        @Test func `extraction from an optional UUID column`() throws {
            #expect(try PostgreSQL().render(Fixtures.User.columns.referrerID.extractVersion().fragment).sql == #"uuid_extract_version("users"."referrerID")"#)
        }

        @Test func `generation inside a select`() throws {
            let sql = try PostgreSQL().render(Fixtures.User.select { _ in PostgreSQL.UUID.v7() }.query).sql
            #expect(sql.hasPrefix("SELECT uuidv7()"))
        }
    }
}
