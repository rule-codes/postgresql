extension PostgreSQL {
    public enum Handling: Sendable, Hashable, CaseIterable {
        case rejected

        case ignored
    }
}

extension PostgreSQL.Handling {
    var exists: String {
        switch self {
        case .rejected: ""
        case .ignored: "IF EXISTS "
        }
    }

    var absent: String {
        switch self {
        case .rejected: ""
        case .ignored: "IF NOT EXISTS "
        }
    }
}
