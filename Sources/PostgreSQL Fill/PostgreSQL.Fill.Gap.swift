#if Socket && !os(Windows)
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        public struct Gap: Hashable, Sendable, CustomStringConvertible {
            public var table: String
            public var column: String?
            public var reason: String

            public init(table: String, column: String? = nil, reason: String) {
                self.table = table
                self.column = column
                self.reason = reason
            }
        }
    }

    extension PostgreSQL.Fill.Gap {
        public var description: String { "\(table)\(column.map { ".\($0)" } ?? ""): \(reason)" }
    }
#endif
