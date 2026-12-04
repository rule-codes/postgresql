extension PostgreSQL.Search.Headline {
    /// The text written before and after each match: `StartSel`, `StopSel`.
    public struct Selection: Sendable, Hashable {
        /// Written before each match: `StartSel`.
        public var start: String?

        /// Written after each match: `StopSel`.
        public var stop: String?

        public init(start: String? = nil, stop: String? = nil) {
            self.start = start
            self.stop = stop
        }
    }
}
