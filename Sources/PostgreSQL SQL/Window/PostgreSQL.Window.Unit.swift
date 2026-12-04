extension PostgreSQL.Window {
    /// What a window frame's bounds count: rows, values of the ordering, or peer groups.
    public enum Unit: Sendable, Hashable, CaseIterable {
        case rows
        case range
        case groups
    }
}

extension PostgreSQL.Window.Unit {
    var keyword: String {
        switch self {
        case .rows: "ROWS"
        case .range: "RANGE"
        case .groups: "GROUPS"
        }
    }
}
