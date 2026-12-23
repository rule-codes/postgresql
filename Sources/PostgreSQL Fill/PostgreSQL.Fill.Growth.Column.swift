#if Socket && os(Linux)
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        public struct Column: Hashable, Sendable {
            public var name: String
            public var value: String

            public init(name: String, value: String) {
                self.name = name
                self.value = value
            }
        }
    }
#endif
