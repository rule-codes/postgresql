import PostgreSQL
import PostgreSQL_SQL
import PostgreSQL_SQL_Test_Support
import SQL
import SQL_Macros
import Testing

@Suite struct `PostgreSQL.Laws Tests` {
    @Test func `A declared type has a name, also where the value is optional`() {
        #expect(PostgreSQL.Laws.declares(Int.self))
        #expect(PostgreSQL.Laws.declares(String.self))
        #expect(PostgreSQL.Laws.declares(Bool.self))
    }

    @Test func `A collection binds as an array, or as nothing where it is absent`() {
        #expect(PostgreSQL.Laws.collects(PostgreSQL.Array<String>(["a", "b"])))
        #expect(PostgreSQL.Laws.collects(PostgreSQL.Array<String>?.none))
    }

    @Test func `A search document and a JSON document take an index`() {
        #expect(PostgreSQL.Laws.indexes(`Search Tests`.Fixtures.Document.self, on: \.search, as: "searched"))
        #expect(PostgreSQL.Laws.indexes(`JSONB Tests`.Fixtures.User.self, on: \.settings, as: "documented"))
    }
}
