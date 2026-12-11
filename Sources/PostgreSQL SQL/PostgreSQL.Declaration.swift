public import ISO_9075

extension PostgreSQL {
    public struct Declaration: Sendable, Hashable {
        public let name: String
        public let kind: ISO.`9075`.Value.Kind

        public init(_ name: String, _ kind: ISO.`9075`.Value.Kind) {
            self.name = name
            self.kind = kind
        }
    }
}
