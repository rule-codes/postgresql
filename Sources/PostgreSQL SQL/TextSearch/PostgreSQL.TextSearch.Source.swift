public import SQL

extension PostgreSQL.TextSearch {
    public struct Source<On: SQL.Table>: Sendable, Hashable {
        public let column: String
        public let weight: Weight

        public init<Value>(_ column: KeyPath<On.TableColumns, SQL.TableColumn<On, Value>>, weight: Weight)
        where Value: SQL.QueryRepresentable & SQL.QueryBindable & _OptionalPromotable<String?> {
            self.column = On.columns[keyPath: column].name
            self.weight = weight
        }
    }
}
