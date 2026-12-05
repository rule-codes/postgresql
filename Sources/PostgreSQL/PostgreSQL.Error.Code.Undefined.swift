public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    /// The objects a statement names that do not exist.
    public struct Undefined: Sendable {}
}

extension PostgreSQL.Error.Code.Undefined {
    /// `undefined_table`.
    public var table: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42P01") }

    /// `undefined_column`.
    public var column: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42703") }
}
