extension PostgreSQL.Wire {
    public enum Handle: Sendable, Hashable {
        case statement(String)
        case portal(String)
    }
}
