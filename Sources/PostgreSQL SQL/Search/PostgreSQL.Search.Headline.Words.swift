public import Cardinal

extension PostgreSQL.Search.Headline {
    /// How many words the excerpt has: `MinWords`, `MaxWords`, `ShortWord`.
    public struct Words: Sendable, Hashable {
        /// The fewest words: `MinWords`.
        public var minimum: Cardinal?

        /// The most words: `MaxWords`.
        public var maximum: Cardinal?

        /// Words this long or shorter are dropped at the start and end of the excerpt: `ShortWord`.
        public var short: Cardinal?

        public init(minimum: Cardinal? = nil, maximum: Cardinal? = nil, short: Cardinal? = nil) {
            self.minimum = minimum
            self.maximum = maximum
            self.short = short
        }
    }
}
