#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        /// Where the proxy passes a connection on to: a host and port, or a Unix-domain socket.
        struct Upstream: Sendable {
            let host: String
            let port: Int
            let socket: String?
        }
    }
#endif
