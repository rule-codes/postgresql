extension PostgreSQL {
    /// Whether a `CREATE` fails on an object of the same name or replaces it (`CREATE OR REPLACE`).
    public enum Creation: Sendable, Hashable, CaseIterable {
        case create
        case replace
    }
}

extension PostgreSQL.Creation {
    var keyword: String {
        switch self {
        case .create: "CREATE"
        case .replace: "CREATE OR REPLACE"
        }
    }
}
