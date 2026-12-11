public import PostgreSQL_SQL

extension PostgreSQL.Error {
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        case server

        case connect

        case tls

        case authentication

        case timeout

        case closed

        case cancelled

        case value
    }
}
