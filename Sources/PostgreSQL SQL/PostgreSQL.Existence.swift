extension PostgreSQL {
    public enum Existence: Sendable, Hashable, CaseIterable {
        case rejected

        case ignored
    }
}

extension PostgreSQL.Existence {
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
