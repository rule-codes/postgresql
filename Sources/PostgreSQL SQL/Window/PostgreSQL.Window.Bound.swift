internal import Cardinal
internal import ISO_9075_Foundation

extension PostgreSQL.Window {
    /// Where a window frame starts or ends.
    public enum Bound: Sendable, Hashable {
        case unboundedPreceding
        case preceding(Cardinal)
        case currentRow
        case following(Cardinal)
        case unboundedFollowing
    }
}

extension PostgreSQL.Window.Bound {
    var queryFragment: ISO.`9075`.Fragment {
        switch self {
        case .unboundedPreceding: "UNBOUNDED PRECEDING"
        case .preceding(let offset): "\(raw: offset.description) PRECEDING"
        case .currentRow: "CURRENT ROW"
        case .following(let offset): "\(raw: offset.description) FOLLOWING"
        case .unboundedFollowing: "UNBOUNDED FOLLOWING"
        }
    }
}
