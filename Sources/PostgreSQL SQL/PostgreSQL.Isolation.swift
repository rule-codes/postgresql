public import ISO_9075

extension PostgreSQL {
    public enum Isolation: String, Hashable, Sendable, CaseIterable {
        case readUncommitted = "READ UNCOMMITTED"
        case readCommitted = "READ COMMITTED"
        case repeatableRead = "REPEATABLE READ"
        case serializable = "SERIALIZABLE"
    }
}

extension PostgreSQL.Isolation {
    public var begin: ISO.`9075`.Fragment {
        switch self {
        case .readUncommitted: Self.statements.readUncommitted
        case .readCommitted: Self.statements.readCommitted
        case .repeatableRead: Self.statements.repeatableRead
        case .serializable: Self.statements.serializable
        }
    }

    private static let statements:
        (
            readUncommitted: ISO.`9075`.Fragment,
            readCommitted: ISO.`9075`.Fragment,
            repeatableRead: ISO.`9075`.Fragment,
            serializable: ISO.`9075`.Fragment
        ) = (
            "BEGIN ISOLATION LEVEL READ UNCOMMITTED",
            "BEGIN ISOLATION LEVEL READ COMMITTED",
            "BEGIN ISOLATION LEVEL REPEATABLE READ",
            "BEGIN ISOLATION LEVEL SERIALIZABLE"
        )
}
