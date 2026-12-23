#if Socket && !os(Windows)
    public import Cardinal
    public import PostgreSQL_SQL

    extension PostgreSQL {
        public struct Fill: Sendable {
            public var size: Cardinal
            public var pins: [Pin]

            public init(size: Cardinal = 1024, pins: [Pin] = []) {
                self.size = size
                self.pins = pins
            }
        }
    }
#endif
