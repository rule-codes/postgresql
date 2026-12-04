public import ISO_9075_Call_Level_Interface
public import PostgreSQL_SQL

extension PostgreSQL {
    /// A failure to reach the server, or one the server reported: what kind it is, its SQLSTATE code when the server
    /// gave one, its message, and the statement it was running.
    ///
    /// Every read, write and listen of ``PostgreSQL/Database`` throws this for what fails in the database rather than
    /// in the caller's own code, so a caller tells a unique violation from a lost connection by ``kind`` and
    /// ``code``, never by the engine's own error types.
    public struct Error: Swift.Error, Hashable, Sendable, CustomStringConvertible {
        /// What failed.
        public var kind: Kind

        /// The SQLSTATE code the server reported, such as ``Code/Violation/unique``. `nil` for a failure on the
        /// client's side: a connection that could not be opened, a timeout, a cancelled task.
        public var code: Code?

        /// The server's message, or a description of what failed on the client's side.
        public var message: String

        /// The server's detail, when it gave one: for a unique violation, the key that already exists.
        public var detail: String?

        /// The statement that was running, when there was one.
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
        var description = "PostgreSQL \(kind) error"
        if let code { description += " \(code)" }
        description += ": \(message)"
        if let detail { description += " (\(detail))" }
        if let statement { description += " - while executing `\(statement)`" }
        return description
    }
}

extension ISO.`9075`.Error {
    /// A ``PostgreSQL/Error`` as the call-level interface's error, for a contract that names no database: a diagnostic
    /// with the server's SQLSTATE and message when the server reported one, otherwise an execution error described by
    /// its kind, message and statement.
    public init(_ error: PostgreSQL.Error) {
        guard let code = error.code, let state = ISO.`9075`.Diagnostic.State(rawValue: code.rawValue) else {
            self = .execution(error.description)
            return
        }
        self = .diagnostic(ISO.`9075`.Diagnostic(state: state, message: error.message))
    }
}

extension PostgreSQL.Error {
    /// A failure the call-level interface reported, as a ``PostgreSQL/Error``: a value that could not be bound or
    /// decoded is ``Kind/value``; any other keeps its description as a ``Kind/server`` error without a code.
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
        /// The engine's error as a ``PostgreSQL/Error``.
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

        /// What kind of failure opening a connection met, by the error underneath.
        private static func kind(connecting underlying: (any Swift.Error)?) -> Kind {
            switch underlying {
            case is NIOSSLError, is BoringSSLError, is NIOSSLExtraError: .tls

            case let error as ChannelError:
                if case .connectTimeout = error { .timeout } else { .connect }

            case let error as PSQLError: PostgreSQL.Error(error).kind
            default: .connect
            }
        }

        /// Any error the engine, the call-level interface or the task can throw, as a ``PostgreSQL/Error``.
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
