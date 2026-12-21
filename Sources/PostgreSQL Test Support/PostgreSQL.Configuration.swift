internal import IETF_RFC_3986
public import PostgreSQL

extension PostgreSQL.Configuration {
    public static var test: Self {
        test(environment: environment)
    }

    public static func test(environment: [Swift.String: Swift.String]) -> Self {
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
        let host: Host
        do throws(PostgreSQL.Configuration.Error) {
            host = try Host(environment["POSTGRES_HOST"] ?? "localhost")
        } catch {
            preconditionFailure("POSTGRES_HOST: \(error)")
        }
        return Self(
            host: host,
            port: environment["POSTGRES_PORT"].flatMap(UInt16.init).map { IETF.RFC.`3986`.URI.Port($0) } ?? 5432,
            user: environment["POSTGRES_USER"] ?? environment["USER"] ?? "postgres",
            password: environment["POSTGRES_PASSWORD"],
            database: environment["POSTGRES_DB"] ?? "swift_postgresql_test",
            tls: tls
        )
    }
}
