import IETF_RFC_3986
import PostgreSQL
import PostgreSQL_SQL
import PostgreSQL_Test_Support
import Testing

@Suite struct `Address Tests` {}

extension `Address Tests` {
    @Test func `takes the first address that is present and not empty, and says which`() throws {
        let taken = try PostgreSQL.Configuration.first(
            of: [nil, "", "postgres://u:p@one.example:5432/first", "postgres://u:p@two.example:5432/second"]
        )
        #expect(taken.index == 2)
        #expect(taken.configuration.database == "first")
    }

    @Test func `throws when no address is present and not empty`() {
        #expect(throws: PostgreSQL.Configuration.Error.noAddress) {
            try PostgreSQL.Configuration.first(of: [nil, ""])
        }
    }

    @Test func `throws for a wrong address that is taken and tries no later one`() {
        #expect(throws: PostgreSQL.Configuration.Error.self) {
            try PostgreSQL.Configuration.first(of: ["http://wrong.example/x", "postgres://u:p@two.example:5432/second"])
        }
    }
}
