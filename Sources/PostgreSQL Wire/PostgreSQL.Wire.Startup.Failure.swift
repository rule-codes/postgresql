extension PostgreSQL.Wire.Startup {
    public enum Failure: Swift.Error, Sendable, Hashable {
        case refused([PostgreSQL.Wire.Field.Value])
        case unsupported(PostgreSQL.Wire.Backend.Authentication)
        case unexpected(PostgreSQL.Wire.Backend)
        case answer
    }
}
