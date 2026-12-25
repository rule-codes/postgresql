#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy.Board {
        struct State {
            var reception: PostgreSQL.Proxy.Reception = .forwarded
            var links: [PostgreSQL.Proxy.Link] = []
            var forwarded = 0
            var hold: PostgreSQL.Proxy.Hold?
        }
    }
#endif
