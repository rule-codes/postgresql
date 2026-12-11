extension PostgreSQL {
    public enum Justification: String, Sendable, Hashable, CaseIterable {
        case days

        case hours

        case interval
    }
}
