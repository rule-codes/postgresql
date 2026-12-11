extension PostgreSQL {
    public enum Index: String, Sendable, Hashable, CaseIterable {
        case gin = "GIN"

        case gist = "GIST"

        case btree = "BTREE"
    }
}
