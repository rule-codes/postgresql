extension PostgreSQL {
    /// What a `DROP` does with the objects that depend on the one it drops: refuse (`RESTRICT`), or drop them too
    /// (`CASCADE`).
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
