extension PostgreSQL.Wire.Query {
    public enum Failure: Swift.Error, Sendable, Hashable {
        case unexpected(PostgreSQL.Wire.Backend)
        case busy(State)
    }
}
