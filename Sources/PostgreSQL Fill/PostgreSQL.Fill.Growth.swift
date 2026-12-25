#if Socket && os(Linux)
    public import Cardinal
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        public struct Growth: Hashable, Sendable {
            public var target: String
            public var size: Cardinal
            public var columns: [Column]
            public var pins: [Pin]

            public init(target: String, size: Cardinal = 1024, columns: [Column] = [], pins: [Pin] = []) {
                self.target = target
                self.size = size
                self.columns = columns
                self.pins = pins
            }
        }
    }
#endif
