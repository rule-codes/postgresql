public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.Table {
    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).arrayAgg() }
    }

    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).arrayAgg(filter: filter($0)) }
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }

    public static func jsonbAgg(
        of expression: (TableColumns) -> some SQL.QueryExpression
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.asSelect().select { _ in expression(columns).jsonbAgg() }
    }

    public static func jsonbAgg<Expression: SQL.QueryExpression, Filter: SQL.QueryExpression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.asSelect().select { _ in expression(columns).jsonbAgg(filter: filter(columns)) }
    }

    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_gin") ON \(indexTarget) USING GIN (\(quote: columnName)\(operators.suffix))"
        )
    }

    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        path: [String],
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(path.joined(separator: "_"))_gin") ON \(indexTarget) USING GIN ((\(quote: columnName) #> \(PostgreSQL.JSON.textArrayLiteral(path)))\(operators.suffix))"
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

extension SQL.Table {
    public static func addSearchVector(
        _ name: String,
        sources: [PostgreSQL.TextSearch.Source<Self>],
        ifNotExists: Bool = false,
        configuration: PostgreSQL.TextSearch.Configuration
    ) -> SQL.Expression<()> {
        precondition(!sources.isEmpty, "a search vector needs at least one source column")
        let vector = sources.map { source -> ISO.`9075`.Fragment in
            "setweight(to_tsvector(\(configuration.queryFragment), coalesce(\(quote: source.column), '')), \(text: source.weight.rawValue))"
        }
        return SQL.Expression(
            "ALTER TABLE \(Self.self) ADD COLUMN \(raw: ifNotExists ? "IF NOT EXISTS " : "")\(quote: name) TSVECTOR GENERATED ALWAYS AS (\(vector.joined(separator: " || "))) STORED"
        )
    }

    public static func createGINIndex<Value: PostgreSQL.TextSearch.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        searchIndex(name: name, on: columns[keyPath: column].name, method: "GIN")
    }

    public static func createGiSTIndex<Value: PostgreSQL.TextSearch.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        searchIndex(name: name, on: columns[keyPath: column].name, method: "GIST")
    }

    private static func searchIndex(name: String?, on column: String, method: String) -> SQL.Expression<()> {
        SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(column)_\(method.lowercased())") ON \(Self.self) USING \(raw: method) (\(quote: column))"
        )
    }
}
