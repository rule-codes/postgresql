extension PostgreSQL.JSON {
    /// What `jsonb_set` does when the path's last key is missing.
    public enum Missing: Sendable, Hashable, CaseIterable {
        case create
        case skip
    }
}
