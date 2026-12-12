public import ISO_9075_Call_Level_Interface
public import PostgreSQL_SQL

extension PostgreSQL {
    public struct Error: Swift.Error, Hashable, Sendable, CustomStringConvertible {
        public var kind: Kind

        public var code: Code?

        public var message: String

        public var detail: String?

        public var statement: String?

        public init(kind: Kind, code: Code? = nil, message: String, detail: String? = nil, statement: String? = nil) {
            self.kind = kind
            self.code = code
            self.message = message
            self.detail = detail
            self.statement = statement
        }
    }
}

extension PostgreSQL.Error {
    public var description: String {
        var description = "PostgreSQL "
        description.reserveCapacity(
            48 + message.utf8.count + (code?.description.utf8.count ?? 0) + (detail?.utf8.count ?? 0) + (statement?.utf8.count ?? 0)
        )
        description += kind.rawValue
        description += " error"
        if let code {
            description += " "
            description += code.description
        }
        description += ": "
        description += message
        if let detail {
            description += " ("
            description += detail
            description += ")"
        }
        if let statement {
            description += " - while executing `"
            description += statement
            description += "`"
        }
        return description
    }
}

extension ISO.`9075`.Error {
    public init(_ error: PostgreSQL.Error) {
        guard let code = error.code, let state = ISO.`9075`.Diagnostic.State(rawValue: code.rawValue) else {
            self = .execution(error.description)
            return
        }
        self = .diagnostic(ISO.`9075`.Diagnostic(state: state, message: error.message))
    }
}

extension PostgreSQL.Error {
    public init(_ error: ISO.`9075`.Error) {
        switch error {
        case .binding(let failure): self.init(kind: .value, message: "\(failure)")
        case .decoding(let reason): self.init(kind: .value, message: reason)
        case .connection(let reason): self.init(kind: .connect, message: reason)
        case .execution(let reason), .transaction(let reason): self.init(kind: .server, message: reason)

        case .diagnostic(let diagnostic):
            self.init(kind: .server, code: Code(rawValue: diagnostic.state.rawValue), message: diagnostic.message)
        }
    }
}

#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import NIOSSL
    package import PostgresNIO

    extension PostgreSQL.Error {
        package init(_ error: PSQLError, statement: String? = nil) {
            let statement = statement ?? error.query.map(\.sql)
            if let info = error.serverInfo, let state = info[.sqlState] {
                let code = Code(rawValue: state)
                let kind: Kind =
                    switch code.class {
                    case "28": .authentication
                    case "57" where code != .queryCanceled && code != .cannotConnectNow: .closed
                    case "57" where code == .queryCanceled: .cancelled
                    case "57", "53", "08", "3D": .connect
                    default: .server
                    }
                self.init(
                    kind: kind,
                    code: code,
                    message: info[.message] ?? "\(error.code)",
                    detail: info[.detail],
                    statement: statement
                )
                return
            }
            let underlying = error.underlying.map { "\($0)" }
            let message = underlying.map { "\(error.code): \($0)" } ?? "\(error.code)"
            let kind: Kind =
                switch error.code {
                case .sslUnsupported, .failedToAddSSLHandler, .receivedUnencryptedDataAfterSSLRequest: .tls
                case .unsupportedAuthMechanism, .authMechanismRequiresPassword, .saslError: .authentication
                case .queryCancelled: .cancelled
                case .clientClosedConnection, .serverClosedConnection, .uncleanShutdown, .poolClosed: .closed
                case .connectionError: Self.kind(connecting: error.underlying)
                default: .server
                }
            self.init(kind: kind, message: message, statement: statement)
        }

        private static func kind(connecting underlying: (any Swift.Error)?) -> Kind {
            switch underlying {
            case is NIOSSLError, is BoringSSLError, is NIOSSLExtraError: .tls

            case let error as ChannelError:
                if case .connectTimeout = error { .timeout } else { .connect }

            case let error as PSQLError: PostgreSQL.Error(error).kind
            default: .connect
            }
        }

        package static func translated(_ error: any Swift.Error, statement: String? = nil) -> PostgreSQL.Error {
            switch error {
            case let error as PostgreSQL.Error: error
            case let error as PSQLError: PostgreSQL.Error(error, statement: statement)
            case let error as ISO.`9075`.Error: PostgreSQL.Error(error)
            case is CancellationError: PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled", statement: statement)

            case is NIOSSLError, is BoringSSLError, is NIOSSLExtraError:
                PostgreSQL.Error(kind: .tls, message: "\(error)", statement: statement)

            default: PostgreSQL.Error(kind: .connect, message: "\(error)", statement: statement)
            }
        }
    }
#endif
