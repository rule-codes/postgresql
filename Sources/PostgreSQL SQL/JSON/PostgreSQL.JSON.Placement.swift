extension PostgreSQL.JSON {
    public enum Placement: Sendable, Hashable, CaseIterable {
        case before
        case after
    }
}
