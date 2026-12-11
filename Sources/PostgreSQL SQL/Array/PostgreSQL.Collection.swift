public import SQL

extension PostgreSQL {
    public protocol Collection: SQL.Query.Bindable {
        associatedtype Element: SQL.Query.Bindable & SQL.Query.Decodable
    }
}

extension PostgreSQL.Array: PostgreSQL.Collection where Element: PostgreSQL.Declarable {}

extension Optional: PostgreSQL.Collection where Wrapped: PostgreSQL.Collection {
    public typealias Element = Wrapped.Element
}
