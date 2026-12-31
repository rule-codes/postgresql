public import PostgreSQL
public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public static var test: Self {
        get throws(Error) { try test(environment: environment) }
    }

    public static func test(environment: [Swift.String: Swift.String]) throws(Error) -> Self {
        let given = environment.filter { $0.key.hasPrefix("POSTGRES_") }
        let assumed = [
            "POSTGRES_HOST": "localhost",
            "POSTGRES_PORT": "5432",
            "POSTGRES_USER": environment["USER"] ?? "postgres",
            "POSTGRES_DB": "swift_postgresql_test",
        ]
        var configuration = try Self(environment: assumed.merging(given) { _, given in given })
        configuration.timeout.connect = .seconds(60)
        return configuration
    }
}
