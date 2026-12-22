public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    public struct Undefined: Sendable {}
}

extension PostgreSQL.Error.Code.Undefined {
    public var table: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42P01") }

    public var column: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "42703") }
}

extension PostgreSQL.Error.Code.Undefined: Swift.Equatable {}
extension PostgreSQL.Error.Code.Undefined: Swift.Hashable {}
