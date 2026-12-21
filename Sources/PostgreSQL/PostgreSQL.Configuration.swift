public import Cardinal
internal import Environment
public import File_System
public import IETF_RFC_3986
public import ISO_9075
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

        public var schemas: [ISO.`9075`.Identifier] = []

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
        return directory.path / File.Path.Component(unchecked: ".s.PGSQL.\(port.value)")
    }

    public static var defaultSocketDirectory: File.Directory {
        #if os(Linux) || os(Android)
            File.Directory("/var/run/postgresql")
        #else
            File.Directory("/tmp")
        #endif
    }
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
        var password: Swift.String?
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
            guard let close = authority.firstIndex(of: "]") else { throw .invalidURL(.host, Swift.String(authority)) }
            named = authority[authority.index(after: authority.startIndex)..<close]
            let after = authority[authority.index(after: close)...]
            if !after.isEmpty {
                guard after.hasPrefix(":") else { throw .invalidURL(.host, Swift.String(authority)) }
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
            guard let parsed = UInt16(port), parsed > 0 else { throw .invalidURL(.port, Swift.String(port)) }
            number = parsed
        }

        var tls = TLS(mode: defaultMode)
        var roots: [TLS.Certificate] = []
        for parameter in query.split(separator: "&") {
            let pair = parameter.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let name = Swift.String(pair[0])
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
        let database = path.isEmpty ? user : try Self.decoded(path, .database)

        self.init(host: server, port: IETF.RFC.`3986`.URI.Port(number), user: user, password: password, database: database, tls: tls)
    }

    package static var environment: [Swift.String: Swift.String] {
        Environment.read.all()
    }

    static var account: Swift.String? {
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

    static func mode(_ value: Swift.String) throws(Error) -> TLS.Mode {
        switch value {
        case "disable": .disabled
        case "require": .required
        case "verify-full": .verified
        default: throw .invalidURL(.sslmode, value)
        }
    }

    static func decoded(_ text: Substring, _ part: Error.Part) throws(Error) -> Swift.String {
        guard text.contains("%") else { return Swift.String(text) }
        var bytes: [UInt8] = []
        var index = text.utf8.startIndex
        let utf8 = text.utf8
        while index < utf8.endIndex {
            let byte = utf8[index]
            if byte == UInt8(ascii: "%") {
                let first = utf8.index(after: index)
                guard first < utf8.endIndex, utf8.index(after: first) < utf8.endIndex,
                    let high = Self.hex(utf8[first]), let low = Self.hex(utf8[utf8.index(after: first)])
                else { throw .invalidURL(part, Swift.String(text)) }
                bytes.append(high << 4 | low)
                index = utf8.index(first, offsetBy: 2)
            } else {
                bytes.append(byte)
                index = utf8.index(after: index)
            }
        }
        guard let decoded = Swift.String(validating: bytes, as: UTF8.self) else { throw .invalidURL(part, Swift.String(text)) }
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

#if Socket && !os(Windows)
    extension PostgreSQL.Configuration {
        var parameters: [PostgreSQL.Wire.Parameter] {
            let limit = timeout.statement + .seconds(1)
            let milliseconds = limit.components.seconds * 1_000 + limit.components.attoseconds / 1_000_000_000_000_000
            var parameters = [
                PostgreSQL.Wire.Parameter(name: "statement_timeout", value: "\(milliseconds)"),
                PostgreSQL.Wire.Parameter(name: "TimeZone", value: "UTC"),
            ]
            if !schemas.isEmpty {
                let searched = schemas.map(\.delimited).joined(separator: ",")
                parameters.append(PostgreSQL.Wire.Parameter(name: "search_path", value: searched))
            }
            return parameters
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
