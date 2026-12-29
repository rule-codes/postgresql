#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Testing

    extension PostgreSQL.Test {
        static func record(_ failure: String, at sourceLocation: SourceLocation) {
            Issue.record(Comment(rawValue: failure), sourceLocation: sourceLocation)
        }
    }
#endif
