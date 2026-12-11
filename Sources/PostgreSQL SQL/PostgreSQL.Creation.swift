extension PostgreSQL {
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
