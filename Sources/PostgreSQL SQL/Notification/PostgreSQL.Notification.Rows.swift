extension PostgreSQL.Notification {
    public enum Rows: Sendable, Hashable, CaseIterable {
        case new
        case both
    }
}
