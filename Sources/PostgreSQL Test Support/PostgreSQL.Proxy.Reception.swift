#if (PostgresNIO || Socket) && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Proxy {
        package enum Reception: Sendable {
            case forwarded

            case unanswered

            case refused
        }
    }
#endif
