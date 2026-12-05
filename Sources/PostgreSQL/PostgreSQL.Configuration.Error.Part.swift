public import PostgreSQL_SQL

extension PostgreSQL.Configuration.Error {
    /// A part of a `postgres://` URL.
    public enum Part: String, Hashable, Sendable, CaseIterable {
        case scheme
        case user
        case password
        case host
        case port
        case database
        case sslmode
        case sslrootcert
    }
}
