#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire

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
