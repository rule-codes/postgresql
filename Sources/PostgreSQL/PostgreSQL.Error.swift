public import ISO_9075_Call_Level_Interface
public import PostgreSQL_SQL

#if Socket && !os(Windows)
    internal import PostgreSQL_Wire
#endif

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

#if Socket && !os(Windows)
    extension PostgreSQL.Error {
        init(fields: [PostgreSQL.Wire.Field.Value], statement: Swift.String? = nil) {
            func field(_ name: PostgreSQL.Wire.Field) -> Swift.String? { fields.first { $0.field == name }?.text }
            guard let state = field(.code) else {
                self.init(kind: .server, message: field(.message) ?? "the server refused", detail: field(.detail), statement: statement)
                return
            }
            let code = Code(rawValue: state)
            let kind: Kind =
                switch code.class {
                case "28": .authentication
                case "57" where code != .queryCanceled && code != .cannotConnectNow: .closed
                case "57" where code == .queryCanceled: .cancelled
                case "57", "53", "08", "3D": .connect
                default: .server
                }
            self.init(kind: kind, code: code, message: field(.message) ?? state, detail: field(.detail), statement: statement)
        }
    }
#endif
