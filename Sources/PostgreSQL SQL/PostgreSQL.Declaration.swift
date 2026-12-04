public import ISO_9075_Foundation

extension PostgreSQL {
    /// How PostgreSQL declares a data type: its name in a column or a cast, and the kind of value it binds.
    public struct Declaration: Sendable, Hashable {
        public let name: String
        public let kind: ISO.`9075`.Value.Kind

        public init(_ name: String, _ kind: ISO.`9075`.Value.Kind) {
            self.name = name
            self.kind = kind
        }
    }
}
