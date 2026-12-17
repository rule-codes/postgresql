public import PostgreSQL_SQL

extension PostgreSQL.Configuration.TLS {
    public enum Certificate: Sendable, Hashable {
        case pem(String)

        case file(String)
    }
}
