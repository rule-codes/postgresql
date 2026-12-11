#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        struct Upstream: Sendable {
            let host: String
            let port: Int
            let socket: String?
        }
    }
#endif
