public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    public struct Shutdown: Sendable {}
}

extension PostgreSQL.Error.Code.Shutdown {
    public var admin: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "57P01") }

    public var crash: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "57P02") }
}

extension PostgreSQL.Error.Code.Shutdown: Swift.Equatable {}
extension PostgreSQL.Error.Code.Shutdown: Swift.Hashable {}
