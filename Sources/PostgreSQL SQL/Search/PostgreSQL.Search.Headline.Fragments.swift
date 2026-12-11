public import Cardinal

extension PostgreSQL.Search.Headline {
    public struct Fragments: Sendable, Hashable {
        public var maximum: Cardinal?

        public var delimiter: String?

        public init(maximum: Cardinal? = nil, delimiter: String? = nil) {
            self.maximum = maximum
            self.delimiter = delimiter
        }
    }
}
