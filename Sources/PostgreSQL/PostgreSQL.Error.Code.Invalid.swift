public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    public struct Invalid: Sendable {}
}

extension PostgreSQL.Error.Code.Invalid {
    public var password: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "28P01") }

    public var authorization: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "28000") }

    public var catalog: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "3D000") }
}

extension PostgreSQL.Error.Code.Invalid: Swift.Equatable {}
extension PostgreSQL.Error.Code.Invalid: Swift.Hashable {}
