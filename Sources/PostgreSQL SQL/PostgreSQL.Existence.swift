extension PostgreSQL {
    /// Whether a statement requires its object's state or tolerates it: `.optional` adds `IF EXISTS` to a `DROP`
    /// and `IF NOT EXISTS` to an `ADD`.
    public enum Existence: Sendable, Hashable, CaseIterable {
        case required
        case optional
    }
}

extension PostgreSQL.Existence {
    var exists: String {
        switch self {
        case .required: ""
        case .optional: "IF EXISTS "
        }
    }

    var absent: String {
        switch self {
        case .required: ""
        case .optional: "IF NOT EXISTS "
        }
    }
}
