public import Cardinal
internal import Environment
public import PostgreSQL_SQL

#if canImport(ISO_9945_Kernel_Identity)
    internal import ISO_9945_Kernel_Identity
#elseif os(Windows)
    internal import Microsoft_Windows_32_Identity
#endif

extension PostgreSQL {
    public struct Configuration: Sendable, Hashable {
        // swift-linter:disable:next raw concept
        // REASON: libpq's host, which is a host name, an address, or the directory of a Unix-domain socket; RFC_3986.URI.Host holds only the first two, and ietf-rfc-3986 is not in this package's graph.
        public var host: String

        // swift-linter:disable:next raw concept
        // REASON: libpq's port, which also names the socket file `.s.PGSQL.<port>`; ietf-rfc-3986 is not in this package's graph.
        public var port: UInt16

        public var user: String

        public var password: String?

        public var database: String

        public var tls: TLS

        public var poolSize: Cardinal

        public var timeout: Timeout

        public var schemas: [String] = []

        public init(
            // swift-linter:disable:next raw concept
            // REASON: libpq's host, which is a host name, an address, or the directory of a Unix-domain socket; RFC_3986.URI.Host holds only the first two, and ietf-rfc-3986 is not in this package's graph.
            host: String,
            // swift-linter:disable:next raw concept
            // REASON: libpq's port, which also names the socket file `.s.PGSQL.<port>`; ietf-rfc-3986 is not in this package's graph.
            port: UInt16 = 5432,
            user: String,
            password: String? = nil,
            database: String,
            tls: TLS = .disabled,
            poolSize: Cardinal = 10,
            timeout: Timeout = Timeout()
        ) {
            self.host = host
            self.port = port
            self.user = user
            self.password = password
            self.database = database
            self.tls = tls
            self.poolSize = poolSize
            self.timeout = timeout
        }
    }
}

extension PostgreSQL.Configuration {
    public var socket: String? {
        guard host.hasPrefix("/") else { return nil }
        return "\(host)\(host.hasSuffix("/") ? "" : "/").s.PGSQL.\(port)"
    }

    // swift-linter:disable:next raw concept
    // REASON: a directory that ``host`` names as text, as libpq does; file-system's File.Directory is not in this package's graph.
    public static var defaultSocketDirectory: String {
        #if os(Linux) || os(Android)
            "/var/run/postgresql"
        #else
            "/tmp"
        #endif
    }
}

extension PostgreSQL.Configuration {
    public init(environment: [String: String]) throws(Error) {
        let mode = environment["DATABASE_SSLMODE"] ?? environment["POSTGRES_SSLMODE"]
        if let url = environment["DATABASE_URL"] {
            try self.init(url: url, defaultMode: try mode.map(Self.mode) ?? .disabled)
            return
        }
        func value(_ name: String, _ alternative: String) throws(Error) -> String {
            guard let value = environment[name] ?? environment[alternative] else {
                throw .missing(variable: name + " or " + alternative)
            }
            return value
        }
        let port = try value("DATABASE_PORT", "POSTGRES_PORT")
        guard let number = UInt16(port), number > 0 else { throw .invalidPort(port) }
        var tls = TLS.disabled
        if let mode {
            tls.mode = try Self.mode(mode)
        }
        if let file = environment["DATABASE_SSLROOTCERT"] ?? environment["POSTGRES_SSLROOTCERT"], file != "system" {
            tls.rootCertificates = [.file(file)]
        }
        self.init(
            host: try value("DATABASE_HOST", "POSTGRES_HOST"),
            port: number,
            user: try value("DATABASE_USER", "POSTGRES_USER"),
            password: environment["DATABASE_PASSWORD"] ?? environment["POSTGRES_PASSWORD"],
            database: try value("DATABASE_NAME", "POSTGRES_DB"),
            tls: tls
        )
    }
}

extension PostgreSQL.Configuration {
    // swift-linter:disable:next raw concept
    // REASON: a libpq connection URI, which RFC 3986 does not cover: its host can be a socket directory, given percent-encoded or as the `host` parameter; ietf-rfc-3986 is not in this package's graph.
    public init(url: String, defaultMode: TLS.Mode = .disabled) throws(Error) {
        guard let schemeEnd = url.firstRange(of: "://") else { throw .invalidURL(.scheme, url) }
        let scheme = String(url[..<schemeEnd.lowerBound])
        guard scheme == "postgres" || scheme == "postgresql" else { throw .invalidURL(.scheme, scheme) }

        var rest = url[schemeEnd.upperBound...]
        var query = Substring("")
        if let mark = rest.firstIndex(of: "?") {
            query = rest[rest.index(after: mark)...]
            rest = rest[..<mark]
        }
        var path = Substring("")
        if let slash = rest.firstIndex(of: "/") {
            path = rest[rest.index(after: slash)...]
            rest = rest[..<slash]
        }

        var authority = rest
        var user = ""
        var password: String?
        if let at = authority.lastIndex(of: "@") {
            let userInfo = authority[..<at]
            authority = authority[authority.index(after: at)...]
            if let colon = userInfo.firstIndex(of: ":") {
                user = try Self.decoded(userInfo[..<colon], .user)
                password = try Self.decoded(userInfo[userInfo.index(after: colon)...], .password)
            } else {
                user = try Self.decoded(userInfo, .user)
            }
        }

        var named: Substring
        var port: Substring?
        if authority.hasPrefix("[") {
            guard let close = authority.firstIndex(of: "]") else { throw .invalidURL(.host, String(authority)) }
            named = authority[authority.index(after: authority.startIndex)..<close]
            let after = authority[authority.index(after: close)...]
            if !after.isEmpty {
                guard after.hasPrefix(":") else { throw .invalidURL(.host, String(authority)) }
                port = after.dropFirst()
            }
        } else if let colon = authority.lastIndex(of: ":") {
            named = authority[..<colon]
            port = authority[authority.index(after: colon)...]
        } else {
            named = authority
        }
        var host = try Self.decoded(named, .host)

        var number: UInt16 = 5432
        if let port {
            guard let parsed = UInt16(port), parsed > 0 else { throw .invalidURL(.port, String(port)) }
            number = parsed
        }

        var tls = TLS(mode: defaultMode)
        var roots: [TLS.Certificate] = []
        for parameter in query.split(separator: "&") {
            let pair = parameter.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let name = String(pair[0])
            let value = pair.count > 1 ? pair[1] : ""
            switch name {
            case "sslmode":
                tls.mode = try Self.mode(try Self.decoded(value, .sslmode))

            case "host":
                host = try Self.decoded(value, .host)

            case "sslrootcert":
                let file = try Self.decoded(value, .sslrootcert)
                guard !file.isEmpty else { throw .invalidURL(.sslrootcert, "no file") }
                if file != "system" { roots.append(.file(file)) }

            default:
                continue
            }
        }
        tls.rootCertificates = roots

        if host.isEmpty { host = Self.defaultSocketDirectory }
        if user.isEmpty, host.hasPrefix("/"), let account = Self.account {
            user = account
        }
        guard !user.isEmpty else { throw .invalidURL(.user, "no user") }
        let database = path.isEmpty ? user : try Self.decoded(path, .database)

        self.init(host: host, port: number, user: user, password: password, database: database, tls: tls)
    }

    package static var environment: [String: String] {
        Environment.read.all()
    }

    static var account: String? {
        #if canImport(ISO_9945_Kernel_Identity)
            let id = ISO.`9945`.Kernel.User.Effective.id()
            do throws(ISO.`9945`.Kernel.User.Database.Error) {
                guard let entry = try ISO.`9945`.Kernel.User.Database.find(uid: id), !entry.name.isEmpty else { return nil }
                return entry.name
            } catch {
                return nil
            }
        #elseif os(Windows)
            guard let name = Microsoft.Windows.`32`.Identity.Account.name, !name.isEmpty else { return nil }
            return name
        #else
            return nil
        #endif
    }

    static func mode(_ value: String) throws(Error) -> TLS.Mode {
        switch value {
        case "disable": .disabled
        case "require": .required
        case "verify-full": .verified
        default: throw .invalidURL(.sslmode, value)
        }
    }

    static func decoded(_ text: Substring, _ part: Error.Part) throws(Error) -> String {
        guard text.contains("%") else { return String(text) }
        var bytes: [UInt8] = []
        var index = text.utf8.startIndex
        let utf8 = text.utf8
        while index < utf8.endIndex {
            let byte = utf8[index]
            if byte == UInt8(ascii: "%") {
                let first = utf8.index(after: index)
                guard first < utf8.endIndex, utf8.index(after: first) < utf8.endIndex,
                    let high = Self.hex(utf8[first]), let low = Self.hex(utf8[utf8.index(after: first)])
                else { throw .invalidURL(part, String(text)) }
                bytes.append(high << 4 | low)
                index = utf8.index(first, offsetBy: 2)
            } else {
                bytes.append(byte)
                index = utf8.index(after: index)
            }
        }
        guard let decoded = String(validating: bytes, as: UTF8.self) else { throw .invalidURL(part, String(text)) }
        return decoded
    }

    private static func hex(_ byte: UInt8) -> UInt8? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): byte - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): byte - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): byte - UInt8(ascii: "A") + 10
        default: nil
        }
    }
}

#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import NIOSSL
    package import PostgresNIO

    extension PostgreSQL.Configuration {
        package func client() throws(PostgreSQL.Error) -> PostgresClient.Configuration {
            var configuration: PostgresClient.Configuration
            if let socket {
                configuration = PostgresClient.Configuration(
                    unixSocketPath: socket,
                    username: user,
                    password: password,
                    database: database
                )
            } else {
                try requireNamedHostForVerifiedTLS()
                configuration = PostgresClient.Configuration(
                    host: host,
                    port: Int(port),
                    username: user,
                    password: password,
                    database: database,
                    tls: try tls.engine()
                )
                if tls.mode == .verified {
                    configuration.options.tlsServerName = host
                }
            }
            configuration.options.minimumConnections = 0
            configuration.options.maximumConnections = Int(clamping: poolSize)
            configuration.options.connectTimeout = timeout.connect
            configuration.options.connectionIdleTimeout = .seconds(60)
            configuration.options.keepAliveBehavior = nil
            let limit = timeout.statement + .seconds(1)
            let milliseconds = limit.components.seconds * 1_000 + limit.components.attoseconds / 1_000_000_000_000_000
            configuration.options.additionalStartupParameters = [("statement_timeout", "\(milliseconds)"), ("TimeZone", "UTC")]
            if !schemas.isEmpty {
                configuration.options.additionalStartupParameters.append(("search_path", path))
            }
            return configuration
        }
    }

    extension PostgreSQL.Configuration {
        var path: String {
            schemas.map { "\"" + $0.replacing("\"", with: "\"\"") + "\"" }.joined(separator: ",")
        }
    }

    extension PostgreSQL.Configuration {
        package func connection() throws(PostgreSQL.Error) -> PostgresConnection.Configuration {
            if let socket {
                var connection = PostgresConnection.Configuration(
                    unixSocketPath: socket,
                    username: user,
                    password: password,
                    database: database
                )
                connection.options.connectTimeout = TimeAmount(timeout.connect)
                return connection
            }
            try requireNamedHostForVerifiedTLS()
            let tls: PostgresConnection.Configuration.TLS
            if let configuration = try self.tls.configuration() {
                do {
                    tls = .require(try NIOSSLContext(configuration: configuration))
                } catch {
                    throw PostgreSQL.Error(kind: .tls, message: "\(error)")
                }
            } else {
                tls = .disable
            }
            var connection = PostgresConnection.Configuration(
                host: host,
                port: Int(port),
                username: user,
                password: password,
                database: database,
                tls: tls
            )
            connection.options.connectTimeout = TimeAmount(timeout.connect)
            if self.tls.mode == .verified {
                connection.options.tlsServerName = host
            }
            return connection
        }
    }

    extension PostgreSQL.Configuration {
        func requireNamedHostForVerifiedTLS() throws(PostgreSQL.Error) {
            guard tls.mode == .verified, isAddress(host) else { return }
            throw PostgreSQL.Error(
                kind: .tls,
                message: "verified TLS checks the server's certificate against a host name, and \(host) is an address: connect by the name the certificate is for"
            )
        }

        private func isAddress(_ host: String) -> Bool {
            if host.contains(":") { return true }
            let parts = host.split(separator: ".", omittingEmptySubsequences: false)
            return parts.count == 4 && parts.allSatisfy { part in UInt8(part) != nil }
        }
    }
#endif
