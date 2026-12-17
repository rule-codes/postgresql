#if (PostgresNIO || Socket) && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Proxy.Board {
        struct State {
            var reception: PostgreSQL.Proxy.Reception = .forwarded
            var links: [PostgreSQL.Proxy.Link] = []
            var forwarded = 0
        }
    }
#endif
