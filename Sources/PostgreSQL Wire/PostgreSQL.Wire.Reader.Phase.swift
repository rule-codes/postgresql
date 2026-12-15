extension PostgreSQL.Wire.Reader {
    public enum Phase: Sendable, Hashable {
        case startup
        case encryption(PostgreSQL.Wire.Encryption)
        case authentication(PostgreSQL.Wire.Backend.Authentication)
        case messages
    }
}
