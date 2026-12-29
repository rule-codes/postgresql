public import Cardinal
internal import Environment
public import File_System
public import IETF_RFC_3986
public import ISO_9075_2
public import PostgreSQL_SQL

#if canImport(ISO_9945_Kernel_Identity)
    internal import ISO_9945_Kernel_Identity
#elseif os(Windows)
    internal import Microsoft_Windows_32_Identity
#endif

#if Socket && !os(Windows)
    internal import PostgreSQL_Wire
#endif

extension PostgreSQL {
    public struct Configuration: Sendable, Hashable {
        public var host: Host

        public var port: IETF.RFC.`3986`.URI.Port

        public var user: Swift.String

        public var password: Swift.String?

        public var database: Swift.String

        public var tls: TLS

        public var poolSize: Cardinal

        public var timeout: Timeout

        public var schemas: [ISO.`9075`.`2`.Identifier] = []

        public init(
            host: Host,
            port: IETF.RFC.`3986`.URI.Port = 5432,
            user: Swift.String,
            password: Swift.String? = nil,
            database: Swift.String,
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
    public var socket: File.Path? {
        guard case .socket(let directory) = host else { return nil }
        return socket(in: directory)
    }

    package func socket(in directory: File.Directory) -> File.Path {
        directory.path / File.Path.Component(unchecked: ".s.PGSQL.\(port.value)")
    }

    #if os(Linux) || os(Android)
        public static let defaultSocketDirectory = File.Directory("/var/run/postgresql")
    #else
        public static let defaultSocketDirectory = File.Directory("/tmp")
    #endif
}

extension PostgreSQL.Configuration {
    public init(environment: [Swift.String: Swift.String]) throws(Error) {
        let mode = environment["DATABASE_SSLMODE"] ?? environment["POSTGRES_SSLMODE"]
        if let text = environment["DATABASE_URL"] {
            let uri: IETF.RFC.`3986`.URI
            do {
                uri = try IETF.RFC.`3986`.URI(text)
            } catch {
                throw .invalidURI(error)
            }
            try self.init(uri, defaultMode: try mode.map(Self.mode) ?? .disabled)
            return
        }
        func value(_ name: Swift.String, _ alternative: Swift.String) throws(Error) -> Swift.String {
            guard let value = environment[name] ?? environment[alternative] else {
                throw .missing(variable: name + " or " + alternative)
            }
            return value
        }
        let port = try value("DATABASE_PORT", "POSTGRES_PORT")
        guard let number = UInt16(port), number > 0 else { throw .invalidPort(port) }
        let host = try Host(try value("DATABASE_HOST", "POSTGRES_HOST"))
        var tls = TLS.disabled
        if let mode {
            tls.mode = try Self.mode(mode)
        }
        if let file = environment["DATABASE_SSLROOTCERT"] ?? environment["POSTGRES_SSLROOTCERT"], file != "system" {
            tls.rootCertificates = [.file(file)]
        }
        self.init(
            host: host,
            port: IETF.RFC.`3986`.URI.Port(number),
            user: try value("DATABASE_USER", "POSTGRES_USER"),
            password: environment["DATABASE_PASSWORD"] ?? environment["POSTGRES_PASSWORD"],
            database: try value("DATABASE_NAME", "POSTGRES_DB"),
            tls: tls
        )
    }
}

extension PostgreSQL.Configuration {
    public init(_ uri: IETF.RFC.`3986`.URI, defaultMode: TLS.Mode = .disabled) throws(Error) {
        let url = uri.value
        guard let schemeEnd = url.firstRange(of: "://") else { throw .invalidURL(.scheme, url) }
        let scheme = Swift.String(url[..<schemeEnd.lowerBound])
        guard scheme == "postgres" || scheme == "postgresql" else { throw .invalidURL(.scheme, scheme) }

        let parts: IETF.RFC.`3986`.URI
        do throws(IETF.RFC.`3986`.Error) {
            parts = url.contains("#") ? try Self.withoutFragment(url[schemeEnd.upperBound...], scheme: scheme) : uri
        } catch {
            throw .invalidURI(error)
        }

        var user = ""
        var password: Swift.String?
        if let information = parts.userinfo?.rawValue {
            if let colon = information.firstIndex(of: ":") {
                user = try Self.decoded(information[..<colon], .user)
                password = try Self.decoded(information[information.index(after: colon)...], .password)
            } else {
                user = try Self.decoded(information, .user)
            }
        }

        var written: Substring = ""
        if let named = parts.writtenHost { written = named.text }
        if written.hasPrefix("[") { written = written.dropFirst().dropLast() }
        var host = try Self.decoded(written, .host)

        if let unheld = parts.unheldPort { throw .invalidURL(.port, String(unheld)) }
        let number = parts.port?.value ?? 5432
        guard number > 0 else { throw .invalidURL(.port, "0") }

        var tls = TLS(mode: defaultMode)
        var roots: [TLS.Certificate] = []
        for (name, written) in parts.query?.parameters ?? [] {
            let value = written ?? ""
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

        let server: Host
        if host.isEmpty {
            server = .socket(Self.defaultSocketDirectory)
        } else {
            do throws(Error) {
                server = try Host(host)
            } catch {
                throw .invalidURL(.host, host)
            }
        }
        if user.isEmpty, case .socket = server, let account = Self.account {
            user = account
        }
        guard !user.isEmpty else { throw .invalidURL(.user, "no user") }
        let path = parts.path.segments.joined(separator: "/")
        let database = path.isEmpty ? user : try Self.decoded(path, .database)

        self.init(host: server, port: IETF.RFC.`3986`.URI.Port(number), user: user, password: password, database: database, tls: tls)
    }

    package static var environment: [Swift.String: Swift.String] {
        Environment.read.all()
    }

    static var account: Swift.String? {
        #if canImport(ISO_9945_Kernel_Identity)
            let id = ISO.`9945`.Kernel.User.Effective.id()
            var name: Swift.String?
            let found = Result { () throws(ISO.`9945`.Kernel.User.Database.Error) in try ISO.`9945`.Kernel.User.Database.find(uid: id) }
            if case .success(let entry) = found { name = entry?.name }
            return name
        #elseif os(Windows)
            return Microsoft.Windows32.Identity.Account.name
        #else
            return nil
        #endif
    }

    static func mode(_ value: Swift.String) throws(Error) -> TLS.Mode {
        switch value {
        case "disable": .disabled
        case "require": .required
        case "verify-full": .verified
        default: throw .invalidURL(.sslmode, value)
        }
    }

    private static func withoutFragment(
        _ written: Substring,
        scheme: Swift.String
    ) throws(IETF.RFC.`3986`.Error) -> IETF.RFC.`3986`.URI {
        let body = Self.escaped(written, "#", as: "%23")
        let authority = body.prefix { $0 != "/" && $0 != "?" }
        var userinfo = ""
        var server = authority
        if let at = authority.lastIndex(of: "@") {
            userinfo = Self.escaped(authority[..<at], "@", as: "%40") + "@"
            server = authority[authority.index(after: at)...]
        }
        var host = Swift.String(server)
        if !server.hasPrefix("["), let colon = server.lastIndex(of: ":") {
            host = Self.escaped(server[..<colon], ":", as: "%3A") + Swift.String(server[colon...])
        }
        return try IETF.RFC.`3986`.URI(scheme + "://" + userinfo + host + body.drop { $0 != "/" && $0 != "?" })
    }

    private static func escaped(_ text: some StringProtocol, _ character: Character, as code: Swift.String) -> Swift.String {
        text.split(separator: character, omittingEmptySubsequences: false).joined(separator: code)
    }

    static func decoded(_ text: some StringProtocol, _ part: Error.Part) throws(Error) -> Swift.String {
        guard text.utf8.contains(UInt8(ascii: "%")) else { return Swift.String(text) }
        guard let decoded = IETF.RFC.`3986`.percentDecodedText(text) else { throw .invalidURL(part, Swift.String(text)) }
        return decoded
    }
}

#if Socket && !os(Windows)
    extension PostgreSQL.Configuration {
        var parameters: [PostgreSQL.Wire.Parameter] {
            var parameters = [
                PostgreSQL.Wire.Parameter(name: "statement_timeout", value: "\(milliseconds)"),
                PostgreSQL.Wire.Parameter(name: "TimeZone", value: "UTC"),
            ]
            if !schemas.isEmpty {
                let searched = schemas.map(\.delimited).joined(separator: ",")
                parameters.append(PostgreSQL.Wire.Parameter(name: "search_path", value: searched))
            }
            if let idle = timeout.idle {
                parameters.append(PostgreSQL.Wire.Parameter(name: "idle_in_transaction_session_timeout", value: "\(Self.milliseconds(idle: idle))"))
            }
            return parameters
        }

        private var milliseconds: Int32 {
            let second = Duration.seconds(1)
            guard timeout.statement > .zero else { return 1_000 }
            let longest = Duration.milliseconds(Int32.max)
            let unlimited: Int32 = 0
            guard timeout.statement < longest - second else { return unlimited }
            return Int32(truncatingIfNeeded: (timeout.statement + second).attoseconds / 1_000_000_000_000_000)
        }

        private static func milliseconds(idle: Duration) -> Int32 {
            let unlimited: Int32 = 0
            guard idle > .milliseconds(1) else { return 1 }
            guard idle < .milliseconds(Int32.max) else { return unlimited }
            return Int32(truncatingIfNeeded: idle.attoseconds / 1_000_000_000_000_000)
        }

        func requireNamedHostForVerifiedTLS() throws(PostgreSQL.Error) {
            guard tls.mode == .verified, case .network(let name) = host, name.registeredNameValue == nil else { return }
            throw PostgreSQL.Error(
                kind: .tls,
                message: "verified TLS checks the server's certificate against a host name, and \(host) is an address: connect by the name the certificate is for"
            )
        }
    }
#endif
