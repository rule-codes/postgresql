public import Cardinal
public import PostgreSQL_SQL

extension PostgreSQL {
    /// Where a ``PostgreSQL/Database`` connects, as whom, how securely, and how many connections it keeps.
    ///
    /// Made directly, from a `postgres://` URL with ``init(url:)``, or from the process environment with
    /// ``init(environment:)``.
    public struct Configuration: Sendable, Hashable {
        // swift-linter:disable:next raw concept
        // REASON: libpq's host, which is a host name, an address, or the directory of a Unix-domain socket; RFC_3986.URI.Host holds only the first two, and ietf-rfc-3986 is not in this package's graph.
        /// The server's host name or address, or, when it starts with `/`, the directory that holds the server's
        /// Unix-domain socket, as libpq reads `host`: `/var/run/postgresql`, `/tmp`. See ``socket``.
        public var host: String

        // swift-linter:disable:next raw concept
        // REASON: libpq's port, which also names the socket file `.s.PGSQL.<port>`; ietf-rfc-3986 is not in this package's graph.
        /// The server's port. 5432 by default. A server names its Unix-domain socket after its port too.
        public var port: Int

        /// The role to connect as.
        public var user: String

        /// The role's password, when the server asks for one.
        public var password: String?

        /// The database to connect to.
        public var database: String

        /// Whether, and how strictly, the connection is encrypted. ``TLS/disabled`` by default. A connection over a
        /// Unix-domain socket never leaves the machine and is not encrypted, whatever this says, as with libpq.
        public var tls: TLS

        /// The most connections the database holds open at once. Work beyond that many waits for one to come free.
        public var poolSize: Cardinal

        /// How long opening a connection, waiting for one, and waiting for a statement's answer may take.
        public var timeout: Timeout

        /// The schemas a name without a schema is looked up in, in order, on every connection: the server's
        /// `search_path`. Empty leaves the server's own. A new table without a schema goes to the first that exists.
        public var schemas: [String] = []

        public init(
            // swift-linter:disable:next raw concept
            // REASON: libpq's host, which is a host name, an address, or the directory of a Unix-domain socket; RFC_3986.URI.Host holds only the first two, and ietf-rfc-3986 is not in this package's graph.
            host: String,
            // swift-linter:disable:next raw concept
            // REASON: libpq's port, which also names the socket file `.s.PGSQL.<port>`; ietf-rfc-3986 is not in this package's graph.
            // swift-linter:disable:next int public parameter
            // REASON: a TCP port number, which is neither a count nor a position.
            port: Int = 5432,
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
    @available(
        *,
        deprecated,
        message: "rewrite: PostgreSQL.Configuration(host: $0, port: $1, user: $2, password: $3, database: $4, tls: $5, poolSize: Cardinal(UInt($6)), timeout: .init(connect: $7, acquire: $8, statement: $9))"
    )
    @_disfavoredOverload
    public init(
        host: String,
        port: Int = 5432,
        user: String,
        password: String? = nil,
        database: String,
        tls: TLS = .disabled,
        poolSize: Int = 10,
        connectTimeout: Duration = .seconds(10),
        acquireTimeout: Duration = .seconds(30),
        statementTimeout: Duration = .seconds(30)
    ) {
        self.init(
            host: host,
            port: port,
            user: user,
            password: password,
            database: database,
            tls: tls,
            poolSize: Cardinal(UInt(clamping: poolSize)),
            timeout: Timeout(connect: connectTimeout, acquire: acquireTimeout, statement: statementTimeout)
        )
    }

    @available(*, deprecated, renamed: "timeout.connect")
    public var connectTimeout: Duration {
        get { timeout.connect }
        set { timeout.connect = newValue }
    }

    @available(*, deprecated, renamed: "timeout.acquire")
    public var acquireTimeout: Duration {
        get { timeout.acquire }
        set { timeout.acquire = newValue }
    }

    @available(*, deprecated, renamed: "timeout.statement")
    public var statementTimeout: Duration {
        get { timeout.statement }
        set { timeout.statement = newValue }
    }
}

extension PostgreSQL.Configuration {
    /// The path of the server's Unix-domain socket, when ``host`` names a directory: the file `.s.PGSQL.` and the
    /// ``port`` in that directory, where a PostgreSQL server puts it. `nil` for a host reached over TCP.
    ///
    /// A server on the same machine is usually reached this way, and it can then tell which account connects, so
    /// its `peer` and `trust` rules for local connections ask for no password.
    public var socket: String? {
        guard host.hasPrefix("/") else { return nil }
        return "\(host)\(host.hasSuffix("/") ? "" : "/").s.PGSQL.\(port)"
    }

    // swift-linter:disable:next raw concept
    // REASON: a directory that ``host`` names as text, as libpq does; file-system's File.Directory is not in this package's graph.
    /// The directory a server puts its Unix-domain socket in when nothing says otherwise: `/var/run/postgresql` on
    /// Linux, where the distributions' packages and the official container image put it, and PostgreSQL's own
    /// default `/tmp` elsewhere.
    public static var defaultSocketDirectory: String {
        #if os(Linux) || os(Android)
            "/var/run/postgresql"
        #else
            "/tmp"
        #endif
    }
}

extension PostgreSQL.Configuration {
    /// The configuration the environment names: `DATABASE_URL` when it is set, read by ``init(url:defaultMode:)`` with
    /// `DATABASE_SSLMODE` or `POSTGRES_SSLMODE` as the mode when the URL names none; otherwise the
    /// host, port, user, password and database from `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_USER`,
    /// `DATABASE_PASSWORD` and `DATABASE_NAME`, each falling back to `POSTGRES_HOST`, `POSTGRES_PORT`,
    /// `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`. TLS comes from `DATABASE_SSLMODE` or
    /// `POSTGRES_SSLMODE` (`disable`, `require`, `verify-full`) and `DATABASE_SSLROOTCERT` or `POSTGRES_SSLROOTCERT`.
    ///
    /// - Throws: ``Error/missing(variable:)`` naming a variable that has to be set, ``Error/invalidPort(_:)``, or the
    ///   URL's ``Error/invalidURL(_:_:)``.
    public init(environment: [String: String]) throws(Error) {
        let mode = environment["DATABASE_SSLMODE"] ?? environment["POSTGRES_SSLMODE"]
        if let url = environment["DATABASE_URL"] {
            try self.init(url: url, defaultMode: try mode.map(Self.mode) ?? .disabled)
            return
        }
        func value(_ names: String...) throws(Error) -> String {
            guard let value = names.lazy.compactMap({ environment[$0] }).first else {
                throw .missing(variable: names.joined(separator: " or "))
            }
            return value
        }
        let port = try value("DATABASE_PORT", "POSTGRES_PORT")
        guard let number = Int(port), (1...65535).contains(number) else { throw .invalidPort(port) }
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

#if canImport(Foundation)
    internal import Foundation
#endif

extension PostgreSQL.Configuration {
    // swift-linter:disable:next raw concept
    // REASON: a libpq connection URI, which RFC 3986 does not cover: its host can be a socket directory, given percent-encoded or as the `host` parameter; ietf-rfc-3986 is not in this package's graph.
    /// The configuration a `postgres://` or `postgresql://` URL names, as managed hosts hand them out:
    /// `postgres://user:password@host:port/database?sslmode=verify-full&sslrootcert=/path/to/root.pem`.
    ///
    /// The user, password, host and database are percent-decoded. The port defaults to 5432 and the database to the
    /// user.
    ///
    /// A server on the same machine is named by the directory of its Unix-domain socket, as libpq reads it: a host
    /// that starts with `/`, written percent-encoded (`postgres://%2Ftmp/database`) or as the `host` parameter
    /// (`postgres:///database?host=/tmp`). A URL that names no host means the socket in
    /// ``defaultSocketDirectory``. A socket URL that names no user means the account the process runs as, which is
    /// who a server's `peer` rule lets in: `postgres:///database` is that server, that account and the database
    /// named. See ``socket``.
    ///
    /// `sslmode` is `disable`, `require` or `verify-full`; a URL that names none takes `defaultMode`. `sslrootcert`
    /// names a PEM file of extra roots for `verify-full`, or `system` for the system's alone. `host` names the host
    /// in place of the one before the path. Other query parameters are ignored. The pool size and timeouts take their
    /// defaults.
    ///
    /// A managed host's address often names no mode while its server requires TLS: pass `defaultMode: .required`
    /// for such an address, and an address that names its own mode keeps it.
    ///
    /// - Throws: ``Error/invalidURL(_:_:)`` naming the part that is wrong.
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

        var number = 5432
        if let port {
            guard let parsed = Int(port), (1...65535).contains(parsed) else { throw .invalidURL(.port, String(port)) }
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

    /// The name of the account the process runs as, which a server's `peer` rule compares the role with.
    static var account: String? {
        #if canImport(Foundation)
            let name = ProcessInfo.processInfo.userName
            return name.isEmpty ? nil : name
        #else
            return nil
        #endif
    }

    /// The TLS mode an `sslmode` value names.
    static func mode(_ value: String) throws(Error) -> TLS.Mode {
        switch value {
        case "disable": .disabled
        case "require": .required
        case "verify-full": .verified
        default: throw .invalidURL(.sslmode, value)
        }
    }

    /// `text` with its `%XX` escapes decoded, as UTF-8.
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
        /// The engine's configuration for this one: over the Unix-domain socket ``socket`` names, unencrypted, or
        /// else over TCP. Reads the root certificate files, so it throws
        /// ``PostgreSQL/Error/Kind/tls`` for one that can't be read or holds no certificate.
        ///
        /// The pool runs no keep-alive query: the engine's has no time limit, so on a connection whose other end went
        /// silent it waits for ever, and the pool can then neither lend that connection nor close it (#37). A dead
        /// idle connection is closed by the idle timeout instead, or given up by the statement limit once lent.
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
                    port: port,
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
            configuration.options.additionalStartupParameters = [("statement_timeout", "\(milliseconds)")]
            if !schemas.isEmpty {
                configuration.options.additionalStartupParameters.append(("search_path", path))
            }
            return configuration
        }
    }

    extension PostgreSQL.Configuration {
        /// ``schemas`` as the server reads `search_path`: each name quoted, so a name is taken as it is written.
        var path: String {
            schemas.map { "\"" + $0.replacing("\"", with: "\"\"") + "\"" }.joined(separator: ",")
        }
    }

    extension PostgreSQL.Configuration {
        /// The engine's configuration for one connection outside the pool: the probe that finds out why the pool
        /// can't connect.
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
                port: port,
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
        /// ``TLS/Mode/verified`` checks the certificate against the host's name, and an address has none: the engine
        /// would then check no name at all. So an address with verified TLS is refused before anything connects.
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
