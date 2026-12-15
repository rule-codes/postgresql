extension PostgreSQL.Wire {
    public struct Column: Sendable, Hashable {
        public var name: String
        public var table: UInt32
        public var attribute: Int16
        public var kind: Kind
        public var size: Int16
        public var modifier: Int32
        public var format: Format

        public init(
            name: String,
            table: UInt32 = 0,
            attribute: Int16 = 0,
            kind: Kind,
            size: Int16,
            modifier: Int32 = -1,
            format: Format
        ) {
            self.name = name
            self.table = table
            self.attribute = attribute
            self.kind = kind
            self.size = size
            self.modifier = modifier
            self.format = format
        }
    }
}
