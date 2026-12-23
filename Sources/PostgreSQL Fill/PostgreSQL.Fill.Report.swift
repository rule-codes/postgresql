#if Socket && !os(Windows)
    public import Cardinal
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        public struct Report: Hashable, Sendable {
            public var rows: [String: Cardinal]
            public var gaps: [Gap]

            public init(rows: [String: Cardinal] = [:], gaps: [Gap] = []) {
                self.rows = rows
                self.gaps = gaps
            }
        }
    }
#endif
