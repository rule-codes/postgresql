extension PostgreSQL {
    public enum Basis: Sendable, Hashable, CaseIterable {
        case population

        case sample
    }
}

extension PostgreSQL.Basis {
    var suffix: String {
        switch self {
        case .population: "pop"
        case .sample: "samp"
        }
    }
}
