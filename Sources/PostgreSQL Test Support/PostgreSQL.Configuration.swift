public import PostgreSQL

extension PostgreSQL.Configuration {
    public static var test: Self {
        test(environment: environment)
    }

    public static func test(environment: [String: String]) -> Self {
        var tls = TLS.disabled
        switch environment["POSTGRES_SSLMODE"] {
        case nil, "disable": break
        case "require": tls = .required
        case "verify-full": tls = .verified
        case let mode?: preconditionFailure("POSTGRES_SSLMODE \(mode) is none of disable, require, verify-full")
        }
        if let file = environment["POSTGRES_SSLROOTCERT"] {
            tls.rootCertificates = [.file(file)]
        }
        return Self(
            host: environment["POSTGRES_HOST"] ?? "localhost",
            port: environment["POSTGRES_PORT"].flatMap(UInt16.init) ?? 5432,
            user: environment["POSTGRES_USER"] ?? environment["USER"] ?? "postgres",
            password: environment["POSTGRES_PASSWORD"],
            database: environment["POSTGRES_DB"] ?? "swift_postgresql_test",
            tls: tls
        )
    }
}
