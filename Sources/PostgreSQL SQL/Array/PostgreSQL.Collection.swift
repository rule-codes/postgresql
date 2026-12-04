public import SQL

extension PostgreSQL {
    /// A value PostgreSQL stores as an array: `PostgreSQL.Array`, or an optional one.
    public protocol Collection: SQL.QueryBindable {
        associatedtype Element: SQL.QueryBindable & SQL.QueryDecodable
    }
}

extension PostgreSQL.Array: PostgreSQL.Collection where Element: PostgreSQL.Declarable {}

extension Optional: PostgreSQL.Collection where Wrapped: PostgreSQL.Collection {
    public typealias Element = Wrapped.Element
}
