extension PostgreSQL.JSON {
    /// Where `jsonb_insert` puts a value relative to the path's target.
    public enum Placement: Sendable, Hashable, CaseIterable {
        case before
        case after
    }
}
