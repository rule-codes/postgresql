#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        package enum Reception: Sendable {
            case forwarded

            case unanswered

            case refused
        }
    }
#endif
