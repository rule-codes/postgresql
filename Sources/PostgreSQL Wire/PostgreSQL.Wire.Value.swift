public import Byte

extension PostgreSQL.Wire {
    public struct Value: Sendable, Hashable {
        public var kind: Kind
        public var format: Format
        public var bytes: [Byte]?

        public init(kind: Kind, format: Format, bytes: [Byte]?) {
            self.kind = kind
            self.format = format
            self.bytes = bytes
        }
    }
}

extension PostgreSQL.Wire.Value {
    static let epoch: Int64 = 946_684_800
}
