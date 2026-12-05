extension PostgreSQL {
    /// What a schema statement does when the object it names already exists (`ADD`) or is missing (`DROP`).
    public enum Existence: Sendable, Hashable, CaseIterable {
        /// The statement fails with an error. This is PostgreSQL's default.
        case rejected

        /// The statement does nothing (`IF NOT EXISTS`, `IF EXISTS`).
        case ignored
    }
}

extension PostgreSQL.Existence {
    var exists: String {
        switch self {
        case .rejected: ""
        case .ignored: "IF EXISTS "
        }
    }

    var absent: String {
        switch self {
        case .rejected: ""
        case .ignored: "IF NOT EXISTS "
        }
    }
}

extension PostgreSQL.Existence {
    @available(*, deprecated, renamed: "rejected")
    public static var required: Self { .rejected }

    @available(*, deprecated, renamed: "ignored")
    public static var optional: Self { .ignored }
}
