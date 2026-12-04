public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    /// The integrity constraint violations of class 23.
    public struct Violation: Sendable {}
}

extension PostgreSQL.Error.Code.Violation {
    /// `unique_violation`.
    public var unique: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23505") }

    /// `foreign_key_violation`.
    public var foreignKey: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23503") }

    /// `not_null_violation`.
    public var notNull: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23502") }

    /// `check_violation`.
    public var check: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23514") }

    /// `exclusion_violation`.
    public var exclusion: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23P01") }
}
