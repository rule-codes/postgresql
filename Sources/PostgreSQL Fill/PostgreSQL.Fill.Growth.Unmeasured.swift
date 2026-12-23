#if Socket && os(Linux)
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        public struct Unmeasured: Hashable, Sendable {
            public var name: String
            public var reason: String

            public init(name: String, reason: String) {
                self.name = name
                self.reason = reason
            }
        }
    }
#endif
