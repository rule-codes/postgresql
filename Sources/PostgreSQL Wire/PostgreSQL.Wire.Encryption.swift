extension PostgreSQL.Wire {
    public enum Encryption: Sendable, Hashable {
        case ssl
        case gss
    }
}
