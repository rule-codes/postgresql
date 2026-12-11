public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    public struct Duplicate: Sendable {}
}

extension PostgreSQL.Error.Code.Duplicate {
    public var table: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42P07") }
}
