extension PostgreSQL {
    public enum Regression: String, Sendable, Hashable, CaseIterable {
        case slope

        case intercept

        case determination = "r2"
    }
}
