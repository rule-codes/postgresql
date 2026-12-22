#if Socket && !os(Windows)
    public import ISO_9075_Call_Level_Interface
    internal import PostgreSQL
    public import PostgreSQL_SQL

    extension PostgreSQL.Schemas {
        public enum Failure: Swift.Error, Equatable, Sendable {
            case path(found: String, wanted: [String])
            case shared(tables: [String])
            case database(ISO.`9075`.Error)
        }
    }

    extension PostgreSQL.Schemas.Failure: CustomStringConvertible {
        public var description: String {
            switch self {
            case .path(let found, let wanted):
                "the database's connections search \(found.isEmpty ? "nothing" : found), not \(wanted.joined(separator: ", "))"

            case .shared(let tables): "two schemas hold a table named \(tables.joined(separator: ", ")) in the one database"
            case .database(let error): "\(error)"
            }
        }
    }

    extension PostgreSQL.Schemas.Failure: Swift.Hashable {}
#endif
