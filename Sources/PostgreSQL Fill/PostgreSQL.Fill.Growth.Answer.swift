#if Socket && os(Linux)
    public import Cardinal
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        public struct Answer: Hashable, Sendable {
            public var bytes: Cardinal
            public var refusal: String?

            public init(bytes: Cardinal, refusal: String? = nil) {
                self.bytes = bytes
                self.refusal = refusal
            }
        }
    }
#endif
