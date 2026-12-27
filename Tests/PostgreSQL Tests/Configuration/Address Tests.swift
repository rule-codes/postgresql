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

    @Test func `takes the given address as it stands, without the environment and with TLS off`() throws {
        let configuration = try PostgreSQL.Configuration(
            given: "postgres://u@one.example/given",
            variables: ["ADDRESS"],
            environment: ["ADDRESS": "postgres://u@two.example/named"]
        )
        #expect(configuration?.database == "given")
        #expect(configuration?.tls.mode == .disabled)
    }

    @Test func `takes the first named variable that holds an address, and requires TLS`() throws {
        let configuration = try PostgreSQL.Configuration(
            given: nil,
            variables: ["UNSET", "EMPTY", "ADDRESS", "LATER"],
            environment: ["EMPTY": "", "ADDRESS": "postgres://u@one.example/named", "LATER": "postgres://u@two.example/later"]
        )
        #expect(configuration?.database == "named")
        #expect(configuration?.tls.mode == .required)
    }

    @Test func `is nil when no address is given and no named variable holds one`() throws {
        #expect(try PostgreSQL.Configuration(given: nil, variables: ["ADDRESS"], environment: ["OTHER": "postgres://u@h/d"]) == nil)
    }

    @Test func `reads the variables of the process when no environment is given`() throws {
        #expect(try PostgreSQL.Configuration(given: nil, variables: ["POSTGRESQL_TESTS_NAME_NO_SUCH_VARIABLE"]) == nil)
    }

    @Test(arguments: ["", "http://wrong.example/x", "postgres://u@h:port/d"])
    func `throws for a given address that is wrong or empty, and says that it was the given one`(address: String) throws {
        let error = #expect(throws: PostgreSQL.Configuration.Source.Error.self) {
            try PostgreSQL.Configuration(given: address, variables: ["ADDRESS"], environment: ["ADDRESS": "postgres://u@h/d"])
        }
        #expect(try #require(error).source == .given)
    }

    @Test func `throws for a named variable that holds a wrong address, and names it`() throws {
        let error = #expect(throws: PostgreSQL.Configuration.Source.Error.self) {
            try PostgreSQL.Configuration(
                given: nil,
                variables: ["UNSET", "ADDRESS"],
                environment: ["ADDRESS": "http://wrong.example/x"]
            )
        }
        #expect(try #require(error).source == .variable("ADDRESS"))
        #expect(try #require(error).reason == .invalidURL(.scheme, "http"))
    }
}
