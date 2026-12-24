public import ISO_9075_2

extension PostgreSQL {
    public struct Declaration: Sendable, Hashable {
        public let name: String
        public let kind: ISO.`9075`.`2`.Value.Kind

        public init(_ name: String, _ kind: ISO.`9075`.`2`.Value.Kind) {
            self.name = name
            self.kind = kind
        }
    }
}
