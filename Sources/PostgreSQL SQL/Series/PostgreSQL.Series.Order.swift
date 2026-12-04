extension PostgreSQL.Series {
    /// The order in which `generate_subscripts` yields an array's subscripts.
    public enum Order: Sendable, Hashable, CaseIterable {
        case ascending
        case descending
    }
}
