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
                Self.text("the database's connections search ", found.isEmpty ? "nothing" : found, ", not ", listing: wanted, "")

            case .shared(let tables):
                Self.text("two schemas hold a table named ", "", "", listing: tables, " in the one database")

            case .database(let error): "\(error)"
            }
        }
    }

    extension PostgreSQL.Schemas.Failure {
        private static func text(_ head: String, _ found: String, _ middle: String, listing names: [String], _ tail: String) -> String {
            var text = ""
            let fixed = head.utf8.count + found.utf8.count + middle.utf8.count + tail.utf8.count
            text.reserveCapacity(names.reduce(fixed) { $0 + $1.utf8.count + 2 })
            text += head
            text += found
            text += middle
            for (index, name) in names.enumerated() {
                if index > 0 { text += ", " }
                text += name
            }
            text += tail
            return text
        }
    }

    extension PostgreSQL.Schemas.Failure: Swift.Hashable {}
#endif
