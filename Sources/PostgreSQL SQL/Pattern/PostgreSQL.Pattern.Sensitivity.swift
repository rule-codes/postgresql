extension PostgreSQL.Pattern {
    /// Whether a regular expression match tells upper case from lower case: `~` or `~*`.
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
