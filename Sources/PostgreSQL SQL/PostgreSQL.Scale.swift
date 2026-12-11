extension PostgreSQL {
    public enum Scale: Sendable, Hashable, CaseIterable {
        case stored

        case minimum
    }
}
