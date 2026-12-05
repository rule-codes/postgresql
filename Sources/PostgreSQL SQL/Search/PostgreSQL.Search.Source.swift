public import SQL

extension PostgreSQL.Search {
    public struct Source<On: SQL.Table>: Sendable, Hashable {
        public let column: String
        public let weight: Weight

        public init<Value>(_ column: KeyPath<On.TableColumns, SQL.Columns.Stored<On, Value>>, weight: Weight)
        where Value: SQL.Query.Representable & SQL.Query.Bindable & _OptionalPromotable<String?> {
            self.column = On.columns[keyPath: column].name
            self.weight = weight
        }
    }
}
