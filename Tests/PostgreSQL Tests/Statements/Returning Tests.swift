import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Returning Tests` {}

extension `Returning Tests` {
    @Suite struct `Returning` {
        @Test func `an insert returns the chosen columns`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Note.insert { Fixtures.Note.Draft(body: "hi") }.returning { ($0.id, $0.body) }.query
            )
            #expect(rendering.sql.hasSuffix(#"RETURNING "id", "body""#))
        }

        @Test func `an update returns the whole row`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Note.update { $0.body = "edited" }.returning(\.self).query
            )
            #expect(rendering.sql.hasSuffix(#"RETURNING "id", "body""#))
        }

        @Test func `a delete returns one column`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Note.where { $0.id.eq(1) }.delete().returning { $0.id }.query
            )
            #expect(rendering.sql.hasSuffix(#"RETURNING "id""#))
        }
    }
}
