extension PostgreSQL {
    public enum Dependence: Sendable, Hashable, CaseIterable {
        case restrict
        case cascade
    }
}

extension PostgreSQL.Dependence {
    var suffix: String {
        switch self {
        case .restrict: ""
        case .cascade: " CASCADE"
        }
    }
}
