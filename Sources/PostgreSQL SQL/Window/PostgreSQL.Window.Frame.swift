internal import ISO_9075_Foundation

extension PostgreSQL.Window {
    public struct Frame {
        public let unit: PostgreSQL.Window.Unit
        public let start: PostgreSQL.Window.Bound
        public let end: PostgreSQL.Window.Bound?
        public let exclusion: PostgreSQL.Window.Exclusion?

        public init(
            _ unit: PostgreSQL.Window.Unit,
            from start: PostgreSQL.Window.Bound,
            to end: PostgreSQL.Window.Bound? = nil,
            excluding exclusion: PostgreSQL.Window.Exclusion? = nil
        ) {
            self.unit = unit
            self.start = start
            self.end = end
            self.exclusion = exclusion
        }
    }
}

extension PostgreSQL.Window.Frame: Sendable {}

extension PostgreSQL.Window.Frame: Hashable {}

extension PostgreSQL.Window.Frame {
    var queryFragment: ISO.`9075`.Fragment {
        let extent: ISO.`9075`.Fragment =
            switch end {
            case let end?: "BETWEEN \(start.queryFragment) AND \(end.queryFragment)"
            case nil: start.queryFragment
            }
        let exclusion: ISO.`9075`.Fragment = self.exclusion.map { " \(raw: $0.clause)" } ?? ""
        return "\(raw: unit.keyword) \(extent)\(exclusion)"
    }
}
