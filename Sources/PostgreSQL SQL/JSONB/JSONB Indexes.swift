internal import ISO_9075_Foundation
public import SQL

extension SQL.Table {
    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        operatorClass: PostgreSQL.JSON.OperatorClass = .jsonbOps
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_gin") ON \(indexTarget) USING GIN (\(quote: columnName)\(operatorClass.suffix))"
        )
    }

    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        path: [String],
        operatorClass: PostgreSQL.JSON.OperatorClass = .jsonbOps
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(path.joined(separator: "_"))_gin") ON \(indexTarget) USING GIN ((\(quote: columnName) #> \(PostgreSQL.JSON.textArrayLiteral(path)))\(operatorClass.suffix))"
        )
    }

    public static func createBTreeIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_btree") ON \(indexTarget) USING BTREE (\(quote: columnName))"
        )
    }

    private static var indexTarget: ISO.`9075`.Fragment {
        schemaName.map { schema -> ISO.`9075`.Fragment in "\(quote: schema).\(quote: tableName)" } ?? "\(quote: tableName)"
    }
}

extension PostgreSQL.JSON.OperatorClass {
    fileprivate var suffix: ISO.`9075`.Fragment {
        switch self {
        case .jsonbOps: ""
        case .jsonbPathOps: " \(raw: rawValue)"
        }
    }
}
