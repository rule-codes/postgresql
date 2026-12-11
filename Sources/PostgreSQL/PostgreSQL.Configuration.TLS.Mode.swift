public import PostgreSQL_SQL

extension PostgreSQL.Configuration.TLS {
    public enum Mode: Sendable, Hashable {
        case disabled

        case required

        case verified
    }
}
