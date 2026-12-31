extension PostgreSQL.Wire.Query {
    public enum Failure: Swift.Error, Hashable {
        case unexpected(PostgreSQL.Wire.Backend)
        case busy(State)
    }
}
