extension PostgreSQL.Search.Headline {
    public struct Selection: Sendable, Hashable {
        public var start: String?

        public var stop: String?

        public init(start: String? = nil, stop: String? = nil) {
            self.start = start
            self.stop = stop
        }
    }
}
