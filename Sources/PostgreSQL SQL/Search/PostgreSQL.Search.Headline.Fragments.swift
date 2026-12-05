public import Cardinal

extension PostgreSQL.Search.Headline {
    /// How the excerpt is cut into fragments: `MaxFragments`, `FragmentDelimiter`.
    public struct Fragments: Sendable, Hashable {
        /// The most fragments; with none, the excerpt is not fragmented: `MaxFragments`.
        public var maximum: Cardinal?

        /// The text between two fragments: `FragmentDelimiter`.
        public var delimiter: String?

        public init(maximum: Cardinal? = nil, delimiter: String? = nil) {
            self.maximum = maximum
            self.delimiter = delimiter
        }
    }
}
