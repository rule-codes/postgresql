public import Byte
internal import ISO_9075_Foundation
public import IETF_RFC_4122
public import SQL
public import Time

extension PostgreSQL {
    /// A value that a column of PostgreSQL holds, with the type the column is declared with.
    public protocol Declarable: SQL.Query.Bindable {
        static var declaration: PostgreSQL.Declaration { get }
    }

    @available(*, deprecated, renamed: "Declarable")
    public typealias DataType = Declarable
}

extension PostgreSQL.Declarable where Self: BinaryInteger {
    public static var declaration: PostgreSQL.Declaration { .init("INTEGER", .int) }
}

extension PostgreSQL.Declarable where Self: FloatingPoint {
    public static var declaration: PostgreSQL.Declaration { .init("REAL", .double) }
}

extension Int: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension Int8: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension Int16: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension Int32: PostgreSQL.Declarable {}

extension Int64: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension UInt8: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("SMALLINT", .int) }
}

extension UInt16: PostgreSQL.Declarable {}

extension UInt32: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("BIGINT", .int) }
}

extension Float: PostgreSQL.Declarable {}

extension Double: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("DOUBLE PRECISION", .double) }
}

extension Bool: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("BOOLEAN", .bool) }
}

extension String: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("TEXT", .text) }
}

extension [Byte]: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("BYTEA", .blob) }
}

extension Time.Instant: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("TIMESTAMPTZ", .timestamp) }
}

extension IETF.RFC.`4122`.UUID: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("UUID", .uuid) }
}

extension Optional: PostgreSQL.Declarable where Wrapped: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { Wrapped.declaration }
}

extension PostgreSQL.Declarable where Self: RawRepresentable, RawValue: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { RawValue.declaration }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable {
    public func cast<Other: PostgreSQL.Declarable>(
        as _: Other.Type = Other.self
    ) -> some SQL.Query.Expression<Other> {
        SQL.Expression("CAST(\(self) AS \(raw: Other.declaration.name))", as: Other.self)
    }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable & _OptionalProtocol {
    public func cast<Other: _OptionalPromotable & PostgreSQL.Declarable>(
        as _: Other.Type = Other.self
    ) -> some SQL.Query.Expression<Other._Optionalized>
    where Other._Optionalized: PostgreSQL.Declarable {
        SQL.Expression("CAST(\(self) AS \(raw: Other.declaration.name))", as: Other._Optionalized.self)
    }
}

extension SQL.Query.Expression where QueryValue == Int {
    public func cast() -> some SQL.Query.Expression<Double> {
        cast(as: Double.self)
    }
}

extension SQL.Query.Expression where QueryValue == Int? {
    public func cast() -> some SQL.Query.Expression<Double?> {
        cast(as: Double.self)
    }
}
