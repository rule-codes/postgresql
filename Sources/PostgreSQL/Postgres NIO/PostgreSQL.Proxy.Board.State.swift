#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy.Board {
        /// How the proxy meets a new connection, the connections through it, and how many it passed on to the server.
        struct State {
            var reception: PostgreSQL.Proxy.Reception = .forwarded
            var links: [PostgreSQL.Proxy.Link] = []
            var forwarded = 0
        }
    }
#endif
