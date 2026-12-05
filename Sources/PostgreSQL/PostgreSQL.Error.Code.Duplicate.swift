public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    /// The objects a statement creates that exist already.
    public struct Duplicate: Sendable {}
}

extension PostgreSQL.Error.Code.Duplicate {
    /// `duplicate_table`.
    public var table: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42P07") }
}
