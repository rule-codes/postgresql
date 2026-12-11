extension PostgreSQL.Pattern {
    public enum Sensitivity: Sendable, Hashable, CaseIterable {
        case sensitive
        case insensitive
    }
}

extension PostgreSQL.Pattern.Sensitivity {
    var `operator`: String {
        switch self {
        case .sensitive: "~"
        case .insensitive: "~*"
        }
    }
}
