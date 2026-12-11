extension PostgreSQL.JSON {
    public enum Missing: Sendable, Hashable, CaseIterable {
        case create
        case skip
    }
}
