public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public enum Source: Hashable, Sendable {
        case given

        case variable(String)
    }
}
