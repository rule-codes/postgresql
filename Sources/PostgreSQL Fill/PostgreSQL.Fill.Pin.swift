#if Socket && !os(Windows)
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        public struct Pin: Hashable, Sendable {
            public var table: String
            public var column: String
            public var value: String

            public init(table: String, column: String, value: String) {
                self.table = table
                self.column = column
                self.value = value
            }
        }
    }
#endif
