#if PostgresNIO && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Fault.Proxy.Board {
        /// The fault in place, the connections through the proxy, and how many it passed on to the server.
        struct State {
            var fault: PostgreSQL.Fault?
            var links: [PostgreSQL.Fault.Proxy.Link] = []
            var forwarded = 0
        }
    }
#endif
