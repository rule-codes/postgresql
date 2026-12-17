#if (PostgresNIO || Socket) && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Proxy {
        struct Upstream: Sendable {
            let host: String
            let port: Int
            let socket: String?
        }
    }
#endif
