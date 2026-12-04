extension PostgreSQL.Search {
    public protocol Document {}
}

extension PostgreSQL.Search.Vector: PostgreSQL.Search.Document {}

extension Optional: PostgreSQL.Search.Document where Wrapped: PostgreSQL.Search.Document {}
