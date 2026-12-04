extension PostgreSQL {
    /// The set quantifier of an aggregate: every input row, or each distinct value once.
    public enum Quantifier: Sendable, Hashable, CaseIterable {
        case all
        case distinct
    }
}
