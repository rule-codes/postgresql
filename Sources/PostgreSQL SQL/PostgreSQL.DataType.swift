public import Byte
internal import ISO_9075_Foundation
public import RFC_4122
public import SQL
public import Time

extension PostgreSQL {
    public protocol DataType: SQL.QueryBindable {
        static var declaration: PostgreSQL.Declaration { get }
    }
}

extension PostgreSQL.DataType where Self: BinaryInteger {
    public static var declaration: PostgreSQL.Declaration { .init("INTEGER", .int) }
}

extension PostgreSQL.DataType where Self: FloatingPoint {
    public static var declaration: PostgreSQL.Declaration { .init("REAL", .double) }
}

extension Int: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension Int8: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension Int16: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension Int32: PostgreSQL.DataType {}

extension Int64: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension UInt8: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension UInt16: PostgreSQL.DataType {}

extension UInt32: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension Float: PostgreSQL.DataType {}

extension Double: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("DOUBLE PRECISION", .double) }
}

extension Bool: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("BOOLEAN", .bool) }
}

extension String: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("TEXT", .text) }
}

extension [Byte]: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("BYTEA", .blob) }
}

extension Time.Instant: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("TIMESTAMPTZ", .timestamp) }
}

extension IETF.RFC.`4122`.UUID: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { .init("UUID", .uuid) }
}

extension Optional: PostgreSQL.DataType where Wrapped: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { Wrapped.declaration }
}

extension PostgreSQL.DataType where Self: RawRepresentable, RawValue: PostgreSQL.DataType {
    public static var declaration: PostgreSQL.Declaration { RawValue.declaration }
}

extension SQL.QueryExpression where QueryValue: SQL.QueryBindable {
    public func cast<Other: PostgreSQL.DataType>(
        as _: Other.Type = Other.self
    ) -> some SQL.QueryExpression<Other> {
        SQL.Expression("CAST(\(self) AS \(raw: Other.declaration.name))", as: Other.self)
    }
}

extension SQL.QueryExpression where QueryValue: SQL.QueryBindable & _OptionalProtocol {
    public func cast<Other: _OptionalPromotable & PostgreSQL.DataType>(
        as _: Other.Type = Other.self
    ) -> some SQL.QueryExpression<Other._Optionalized>
    where Other._Optionalized: PostgreSQL.DataType {
        SQL.Expression("CAST(\(self) AS \(raw: Other.declaration.name))", as: Other._Optionalized.self)
    }
}

extension SQL.QueryExpression where QueryValue == Int {
    public func cast() -> some SQL.QueryExpression<Double> {
        cast(as: Double.self)
    }
}

extension SQL.QueryExpression where QueryValue == Int? {
    public func cast() -> some SQL.QueryExpression<Double?> {
        cast(as: Double.self)
    }
}
