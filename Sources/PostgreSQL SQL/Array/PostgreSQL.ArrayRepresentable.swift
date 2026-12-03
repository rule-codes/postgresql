public import SQL

extension PostgreSQL {
    public protocol ArrayRepresentable: SQL.QueryBindable {
        associatedtype Element: SQL.QueryBindable & SQL.QueryDecodable
    }
}

extension PostgreSQL.Array: PostgreSQL.ArrayRepresentable where Element: PostgreSQL.DataType {}

extension Optional: PostgreSQL.ArrayRepresentable where Wrapped: PostgreSQL.ArrayRepresentable {
    public typealias Element = Wrapped.Element
}
