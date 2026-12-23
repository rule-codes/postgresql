#if Socket && os(Linux)
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        public struct Request {
            public var name: String
            public var make: () async -> Answer

            public init(name: String, make: @escaping () async -> Answer) {
                self.name = name
                self.make = make
            }
        }
    }
#endif
