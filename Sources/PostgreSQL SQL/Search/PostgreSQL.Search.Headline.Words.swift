public import Cardinal

extension PostgreSQL.Search.Headline {
    public struct Words: Sendable, Hashable {
        public var minimum: Cardinal?

        public var maximum: Cardinal?

        public var short: Cardinal?

        public init(minimum: Cardinal? = nil, maximum: Cardinal? = nil, short: Cardinal? = nil) {
            self.minimum = minimum
            self.maximum = maximum
            self.short = short
        }
    }
}
