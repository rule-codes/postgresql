import File_System
import Foundation
import IETF_RFC_3986
import PostgreSQL
import PostgreSQL_SQL
import PostgreSQL_Test_Support
import Testing

@Suite struct `Configuration Tests` {}

extension PostgreSQL.Configuration {
    fileprivate init(url text: String, defaultMode: TLS.Mode = .disabled) throws {
        try self.init(IETF.RFC.`3986`.URI(text), defaultMode: defaultMode)
    }
}

extension `Configuration Tests` {
    @Suite struct `Configuration from an environment` {
        @Test func `reads the DATABASE variables`() throws {
            let configuration = try PostgreSQL.Configuration(
                environment: [
                    "DATABASE_HOST": "localhost",
                    "DATABASE_PORT": "5432",
                    "DATABASE_NAME": "test_db",
                    "DATABASE_USER": "postgres",
                    "DATABASE_PASSWORD": "secret",
                ]
            )
            #expect(
                try configuration
                    == PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", password: "secret", database: "test_db")
            )
        }

        @Test func `falls back to the POSTGRES variables`() throws {
            let configuration = try PostgreSQL.Configuration(
                environment: ["POSTGRES_HOST": "db", "POSTGRES_PORT": "6543", "POSTGRES_DB": "app", "POSTGRES_USER": "app"]
            )
            #expect(try configuration.host == PostgreSQL.Configuration.Host("db"))
            #expect(configuration.port == 6543)
            #expect(configuration.password == nil)
            #expect(configuration.tls == .disabled)
        }

        @Test func `reads DATABASE_URL before the variables`() throws {
            let configuration = try PostgreSQL.Configuration(
                environment: ["DATABASE_URL": "postgres://u:p@url-host/url_db", "DATABASE_HOST": "variable-host"]
            )
            #expect(try configuration.host == PostgreSQL.Configuration.Host("url-host"))
            #expect(configuration.database == "url_db")
        }

        @Test func `reads TLS from the variables`() throws {
            let configuration = try PostgreSQL.Configuration(
                environment: [
                    "DATABASE_HOST": "h", "DATABASE_PORT": "5432", "DATABASE_NAME": "db", "DATABASE_USER": "user",
                    "DATABASE_SSLMODE": "verify-full", "DATABASE_SSLROOTCERT": "/etc/root.pem",
                ]
            )
            #expect(configuration.tls == .verified(rootCertificates: [.file("/etc/root.pem")]))
        }

        @Test func `reads the TLS variable as the mode of a DATABASE_URL that names none`() throws {
            let named = try PostgreSQL.Configuration(
                environment: ["DATABASE_URL": "postgres://u@h/d?sslmode=verify-full", "DATABASE_SSLMODE": "require"]
            )
            #expect(named.tls.mode == .verified)
            let unnamed = try PostgreSQL.Configuration(
                environment: ["DATABASE_URL": "postgres://u@h/d", "DATABASE_SSLMODE": "require"]
            )
            #expect(unnamed.tls.mode == .required)
            #expect(try PostgreSQL.Configuration(environment: ["DATABASE_URL": "postgres://u@h/d"]).tls.mode == .disabled)
        }

        @Test func `names a missing variable`() {
            #expect(throws: PostgreSQL.Configuration.Error.missing(variable: "DATABASE_HOST or POSTGRES_HOST")) {
                try PostgreSQL.Configuration(environment: ["DATABASE_PORT": "5432", "DATABASE_NAME": "db", "DATABASE_USER": "user"])
            }
        }

        @Test func `refuses a DATABASE_URL that is no URI, and port 0`() throws {
            let error = #expect(throws: PostgreSQL.Configuration.Error.self) {
                try PostgreSQL.Configuration(environment: ["DATABASE_URL": "postgres://u@h:port/d"])
            }
            guard case .invalidURI? = error else {
                Issue.record("\(String(describing: error))")
                return
            }
            #expect(throws: PostgreSQL.Configuration.Error.invalidPort("0")) {
                try PostgreSQL.Configuration(
                    environment: ["DATABASE_HOST": "h", "DATABASE_PORT": "0", "DATABASE_NAME": "db", "DATABASE_USER": "user"]
                )
            }
        }

        @Test func `an error says what is wrong in one sentence`() {
            let errors: [(PostgreSQL.Configuration.Error, String)] = [
                (.missing(variable: "HOST"), "no HOST in the environment"),
                (.invalidPort("x"), "x is not a port"),
                (.invalidURL(.host, "h"), "the URL's host is wrong: h"),
                (.invalidHost("h"), "h is not a host"),
                (.noAddress, "no database address is present and not empty"),
            ]
            for (error, text) in errors { #expect(error.description == text) }
            #expect(PostgreSQL.Configuration.Source.Error(source: .given, reason: .noAddress).description.hasPrefix("the given address: no database"))
            #expect(PostgreSQL.Configuration.Source.Error(source: .variable("A"), reason: .noAddress).description.hasPrefix("A: no database"))
        }

        @Test func `rejects a port that is not a number`() {
            #expect(throws: PostgreSQL.Configuration.Error.invalidPort("five")) {
                try PostgreSQL.Configuration(
                    environment: ["DATABASE_HOST": "h", "DATABASE_PORT": "five", "DATABASE_NAME": "db", "DATABASE_USER": "user"]
                )
            }
        }

        @Test func `defaults the test configuration to the local test database, as the current user`() throws {
            let configuration = try PostgreSQL.Configuration.test(environment: ["USER": "maker"])
            #expect(try configuration.host == PostgreSQL.Configuration.Host("localhost"))
            #expect(configuration.port == 5432)
            #expect(configuration.user == "maker")
            #expect(try PostgreSQL.Configuration.test(environment: [:]).user == "postgres")
            #expect(configuration.password == nil)
            #expect(configuration.database == "swift_postgresql_test")
            #expect(configuration.tls == .disabled)
        }

        @Test func `refuses a test environment it cannot read, in place of a stop`() {
            let refusals: [(variable: String, value: String, error: PostgreSQL.Configuration.Error)] = [
                ("POSTGRES_SSLMODE", "prefer", .invalidURL(.sslmode, "prefer")),
                ("POSTGRES_HOST", "a b", .invalidHost("a b")),
                ("POSTGRES_PORT", "five", .invalidPort("five")),
            ]
            for refusal in refusals {
                #expect(throws: refusal.error) {
                    try PostgreSQL.Configuration.test(environment: [refusal.variable: refusal.value])
                }
            }
        }

        @Test func `takes nothing for the test configuration from the variables of an app`() throws {
            let app = ["DATABASE_URL": "postgres://app@production/orders", "DATABASE_HOST": "production", "DATABASE_NAME": "orders"]
            #expect(try PostgreSQL.Configuration.test(environment: app) == PostgreSQL.Configuration.test(environment: [:]))
        }

        @Test func `lets the environment override the test configuration`() throws {
            let configuration = try PostgreSQL.Configuration.test(
                environment: [
                    "POSTGRES_HOST": "ci", "POSTGRES_PORT": "15432", "POSTGRES_USER": "ci", "POSTGRES_PASSWORD": "pw",
                    "POSTGRES_DB": "ci_db", "POSTGRES_SSLMODE": "verify-full", "POSTGRES_SSLROOTCERT": "/ca.pem",
                ]
            )
            var timeout = PostgreSQL.Configuration.Timeout()
            timeout.connect = .seconds(60)
            #expect(
                try configuration
                    == PostgreSQL.Configuration(
                        host: PostgreSQL.Configuration.Host("ci"),
                        port: 15432,
                        user: "ci",
                        password: "pw",
                        database: "ci_db",
                        tls: .verified(rootCertificates: [.file("/ca.pem")]),
                        timeout: timeout
                    )
            )
        }
    }
}

extension `Configuration Tests` {
    @Suite struct `Configuration from a URL` {
        @Test func `reads every part`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://maker:s3cret@db.example.com:6543/directory")
            #expect(
                try configuration
                    == PostgreSQL.Configuration(
                        host: PostgreSQL.Configuration.Host("db.example.com"),
                        port: 6543,
                        user: "maker",
                        password: "s3cret",
                        database: "directory"
                    )
            )
        }

        @Test func `takes either scheme`() throws {
            #expect(try PostgreSQL.Configuration(url: "postgresql://u@h/d").host == PostgreSQL.Configuration.Host("h"))
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/d").host == PostgreSQL.Configuration.Host("h"))
        }

        @Test func `defaults the port to 5432 and the database to the user`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://maker@host")
            #expect(configuration.port == 5432)
            #expect(configuration.database == "maker")
            #expect(configuration.password == nil)
        }

        @Test func `percent-decodes the user, password and database`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://us%40er:p%3Ass%2Fw%25rd%20%C3%A9@host/d%C3%A9b")
            #expect(configuration.user == "us@er")
            #expect(configuration.password == "p:ss/w%rd é")
            #expect(configuration.database == "déb")
        }

        @Test func `reads a bracketed IPv6 host`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://u@[::1]:5433/d")
            #expect(try configuration.host == PostgreSQL.Configuration.Host("::1"))
            #expect(configuration.port == 5433)
        }

        @Test(arguments: [
            ("disable", PostgreSQL.Configuration.TLS.Mode.disabled),
            ("require", .required),
            ("verify-full", .verified),
        ])
        func `reads sslmode`(value: String, mode: PostgreSQL.Configuration.TLS.Mode) throws {
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/d?sslmode=\(value)").tls.mode == mode)
        }

        @Test func `takes the default mode when the URL names none, and keeps the mode it names`() throws {
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h:5432/d").tls.mode == .disabled)
            #expect(try PostgreSQL.Configuration(url: "postgres://u:p@h:5432/d", defaultMode: .required).tls.mode == .required)
            #expect(
                try PostgreSQL.Configuration(url: "postgres://u@h/d?connect_timeout=5", defaultMode: .required).tls.mode == .required
            )
            #expect(
                try PostgreSQL.Configuration(url: "postgres://u@h/d?sslmode=verify-full", defaultMode: .required).tls.mode == .verified
            )
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/d?sslmode=disable", defaultMode: .required).tls.mode == .disabled)
        }

        @Test func `reads sslrootcert and ignores other parameters`() throws {
            let configuration = try PostgreSQL.Configuration(
                url: "postgres://u@h/d?application_name=rule.law&sslmode=verify-full&sslrootcert=%2Fetc%2Fssl%2Froot.pem"
            )
            #expect(configuration.tls == .verified(rootCertificates: [.file("/etc/ssl/root.pem")]))
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/d?sslmode=verify-full&sslrootcert=system").tls == .verified)
        }

        @Test func `reads a host that starts with a slash as the directory of a Unix-domain socket`() throws {
            let encoded = try PostgreSQL.Configuration(url: "postgres://maker@%2Fvar%2Frun%2Fpostgresql:6543/directory")
            #expect(try encoded.host == PostgreSQL.Configuration.Host("/var/run/postgresql"))
            #expect(encoded.socket == File.Directory("/var/run/postgresql").path / ".s.PGSQL.6543")
            let parameter = try PostgreSQL.Configuration(url: "postgres://maker@ignored/directory?host=%2Ftmp")
            #expect(try parameter.host == PostgreSQL.Configuration.Host("/tmp"))
            #expect(parameter.socket == File.Directory("/tmp").path / ".s.PGSQL.5432")
        }

        @Test func `reads a URL with no host as the default socket, as the account the process runs as`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres:///directory")
            #expect(configuration.host == .socket(PostgreSQL.Configuration.defaultSocketDirectory))
            #expect(configuration.socket == PostgreSQL.Configuration.defaultSocketDirectory.path / ".s.PGSQL.5432")
            #expect(configuration.user == ProcessInfo.processInfo.userName)
            #expect(configuration.password == nil)
            #expect(configuration.database == "directory")
            #expect(try PostgreSQL.Configuration(url: "postgres://u@/d").host == .socket(PostgreSQL.Configuration.defaultSocketDirectory))
            #expect(try PostgreSQL.Configuration(url: "postgres://").database == ProcessInfo.processInfo.userName)
        }

        @Test func `names no socket for a host reached over TCP`() throws {
            #expect(try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "u", database: "d").socket == nil)
            #expect(try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("/tmp/"), port: 5433, user: "u", database: "d").socket == File.Directory("/tmp").path / ".s.PGSQL.5433")
        }

        @Test func `reads a number sign as data, since a connection URL has no fragment`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://u:12#3@h/d?sslmode=require")
            #expect(configuration.user == "u")
            #expect(configuration.password == "12#3")
            #expect(configuration.database == "d")
            #expect(configuration.tls.mode == .required)
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/d#e").database == "d#e")
            #expect(try PostgreSQL.Configuration(url: "postgres://us#er@h/d").user == "us#er")
            #expect(try PostgreSQL.Configuration(url: "postgres://u:1#p@ss@h/d").password == "1#p@ss")
            #expect(try PostgreSQL.Configuration(url: "postgres://u@%2Ftmp%2F#a::1").host == PostgreSQL.Configuration.Host("/tmp/#a:"))
            #expect(
                try PostgreSQL.Configuration(url: "postgres://u@h/d?sslmode=verify-full&sslrootcert=%2Fa#b").tls.rootCertificates
                    == [.file("/a#b")]
            )
        }

        @Test func `keeps the case of a socket directory and of the database`() throws {
            let configuration = try PostgreSQL.Configuration(url: "postgres://U@%2FTmp%2FPg/Db")
            #expect(try configuration.host == PostgreSQL.Configuration.Host("/Tmp/Pg"))
            #expect(configuration.user == "U")
            #expect(configuration.database == "Db")
        }

        @Test func `keeps an empty password and the slashes of a database`() throws {
            #expect(try PostgreSQL.Configuration(url: "postgres://u:@h").password?.isEmpty == true)
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h//").database == "/")
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/a/b/").database == "a/b/")
            #expect(try PostgreSQL.Configuration(url: "postgres://u@h/").database == "u")
        }

        @Test(arguments: [
            "POSTGRES://u@h/d", "postgres:/u@h/d", "postgres:u@h/d", "postgres://u@h#x", "postgres://u@h:5432#x",
            "postgres://u%2#@h/d", "postgres://u@%#/d", "postgres://u@h/d#e#f",
        ])
        func `refuses what is no connection URL`(url: String) {
            #expect(throws: (any Swift.Error).self) { try PostgreSQL.Configuration(url: url) }
        }

        @Test(arguments: [
            ("mysql://u@h/d", PostgreSQL.Configuration.Error.invalidURL(.scheme, "mysql")),
            ("u@h/d", .invalidURL(.scheme, "u@h/d")),
            ("postgres://h/d", .invalidURL(.user, "no user")),
            ("postgres://u@h:0/d", .invalidURL(.port, "0")),
            ("postgres://u@h/d%ff", .invalidURL(.database, "d%ff")),
            ("postgres://u@h/d?sslmode=prefer", .invalidURL(.sslmode, "prefer")),
            ("postgres://u@h/d?sslrootcert=", .invalidURL(.sslrootcert, "no file")),
            ("postgres://u@h/d?sslrootcert", .invalidURL(.sslrootcert, "no file")),
            ("postgres://u@%2Fa%00b/d", .invalidURL(.host, "/a\0b")),
            ("postgres://u@h:65536/d", .invalidURL(.port, "65536")),
        ])
        func `names the part that is wrong`(url: String, error: PostgreSQL.Configuration.Error) {
            #expect(throws: error) { try PostgreSQL.Configuration(url: url) }
        }

        @Test(arguments: ["postgres://u@%2/d", "postgres://u@h:port/d", "postgres://u:%zz@h/d", "postgres://u%2@h/d", "postgres://u@[::1/d"])
        func `refuses a text that is no URI before it reads it`(text: String) {
            #expect(throws: IETF.RFC.`3986`.Error.self) { try IETF.RFC.`3986`.URI(text) }
        }
    }
}
