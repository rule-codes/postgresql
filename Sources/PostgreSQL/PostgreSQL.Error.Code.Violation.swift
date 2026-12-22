public import PostgreSQL_SQL

extension PostgreSQL.Error.Code {
    public struct Violation: Sendable {}
}

extension PostgreSQL.Error.Code.Violation {
    public var unique: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23505") }

    public var foreignKey: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23503") }

    public var notNull: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23502") }

    public var check: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23514") }

    public var exclusion: PostgreSQL.Error.Code { PostgreSQL.Error.Code(rawValue: "23P01") }
}

extension PostgreSQL.Error.Code.Violation: Swift.Equatable {}
extension PostgreSQL.Error.Code.Violation: Swift.Hashable {}
