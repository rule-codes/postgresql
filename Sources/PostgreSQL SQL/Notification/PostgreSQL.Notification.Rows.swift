extension PostgreSQL.Notification {
    /// Which rows a change notification carries: the new row, or the new row and the old one.
    public enum Rows: Sendable, Hashable, CaseIterable {
        case new
        case both
    }
}
