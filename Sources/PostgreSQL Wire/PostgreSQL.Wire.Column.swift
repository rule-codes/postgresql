internal import Product_Macro

extension PostgreSQL.Wire {
    @Memberwise
    public struct Column: Sendable, Hashable {
        public var name: String
        public var table: UInt32 = 0
        public var attribute: Int16 = 0
        public var kind: Kind
        public var size: Int16
        public var modifier: Int32 = -1
        public var format: Format
    }
}
