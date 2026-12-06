#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        /// How the proxy meets a new connection.
        package enum Reception: Sendable {
            /// Passed on to the server.
            case forwarded

            /// Accepted and never answered, as by a server whose process stopped.
            case unanswered

            /// Refused at once, as by a server taken off the network.
            case refused
        }
    }
#endif
