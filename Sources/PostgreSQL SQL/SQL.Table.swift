public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.Table {
    public static func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).array() }
    }

    @available(*, deprecated, renamed: "array(of:)")
    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        array(of: expression)
    }

    public static func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).array(filter: filter($0)) }
    }

    @available(*, deprecated, renamed: "array(of:filter:)")
    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        array(of: expression, filter: filter)
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }

    public static func jsonb(
        of expression: (TableColumns) -> some SQL.Query.Expression
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.select().select { _ in expression(columns).jsonb() }
    }

    @available(*, deprecated, renamed: "jsonb(of:)")
    public static func jsonbAgg(
        of expression: (TableColumns) -> some SQL.QueryExpression
    ) -> SQL.Select<[Byte]?, Self, ()> {
        jsonb(of: expression)
    }

    public static func jsonb<Expression: SQL.Query.Expression, Filter: SQL.Query.Expression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.select().select { _ in expression(columns).jsonb(filter: filter(columns)) }
    }

    @available(*, deprecated, renamed: "jsonb(of:filter:)")
    public static func jsonbAgg<Expression: SQL.QueryExpression, Filter: SQL.QueryExpression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, Self, ()> {
        jsonb(of: expression, filter: filter)
    }

    /// Creates an index of a JSON document column. A GIN index serves containment and key existence with
    /// `operators`; a B-tree index serves equality and order of whole documents and ignores `operators`.
    public static func index<Value: PostgreSQL.JSON.Document>(
        _ method: PostgreSQL.Index = .gin,
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.Columns.Stored<Self, Value>>,
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        let suffix: ISO.`9075`.Fragment = method == .gin ? operators.suffix : ""
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(method.rawValue.lowercased())") ON \(indexTarget) USING \(raw: method.rawValue) (\(quote: columnName)\(suffix))"
        )
    }

    /// Creates an index of the value at `path` in a JSON document column.
    public static func index<Value: PostgreSQL.JSON.Document>(
        _ method: PostgreSQL.Index = .gin,
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.Columns.Stored<Self, Value>>,
        path: [String],
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        let suffix: ISO.`9075`.Fragment = method == .gin ? operators.suffix : ""
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(path.joined(separator: "_"))_\(method.rawValue.lowercased())") ON \(indexTarget) USING \(raw: method.rawValue) ((\(quote: columnName) #> \(PostgreSQL.JSON.textArrayLiteral(path)))\(suffix))"
        )
    }

    @available(*, deprecated, message: "rewrite: index(.gin, name: $0, on: $1, operators: $2)")
    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        index(.gin, name: name, on: column, operators: operators)
    }

    @available(*, deprecated, message: "rewrite: index(.gin, name: $0, on: $1, path: $2, operators: $3)")
    public static func createGINIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>,
        path: [String],
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        index(.gin, name: name, on: column, path: path, operators: operators)
    }

    @available(*, deprecated, message: "rewrite: index(.btree, name: $0, on: $1)")
    public static func createBTreeIndex<Value: PostgreSQL.JSON.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        index(.btree, name: name, on: column)
    }

    private static var indexTarget: ISO.`9075`.Fragment {
        schemaName.map { schema -> ISO.`9075`.Fragment in "\(quote: schema).\(quote: tableName)" } ?? "\(quote: tableName)"
    }
}

extension SQL.Table {
    /// Adds a generated column `name` that holds the text search vector of `sources`, each weighted:
    /// `ALTER TABLE … ADD COLUMN … TSVECTOR GENERATED ALWAYS AS (…) STORED`. With `existing` `.ignored` the column
    /// is added only if it does not exist yet.
    public static func vector(
        _ name: String,
        sources: [PostgreSQL.Search.Source<Self>],
        existing: PostgreSQL.Existence = .rejected,
        configuration: PostgreSQL.Search.Configuration
    ) -> SQL.Expression<()> {
        precondition(!sources.isEmpty, "a search vector needs at least one source column")
        let vector = sources.map { source -> ISO.`9075`.Fragment in
            "setweight(to_tsvector(\(configuration.queryFragment), coalesce(\(quote: source.column), '')), \(text: source.weight.rawValue))"
        }
        return SQL.Expression(
            "ALTER TABLE \(Self.self) ADD COLUMN \(raw: existing.absent)\(quote: name) TSVECTOR GENERATED ALWAYS AS (\(vector.joined(separator: " || "))) STORED"
        )
    }

    @available(*, deprecated, renamed: "vector(_:sources:existing:configuration:)")
    public static func vector(
        _ name: String,
        sources: [PostgreSQL.Search.Source<Self>],
        existence: PostgreSQL.Existence,
        configuration: PostgreSQL.Search.Configuration
    ) -> SQL.Expression<()> {
        vector(name, sources: sources, existing: existence, configuration: configuration)
    }

    @available(*, deprecated, message: "rewrite: vector($0, sources: $1, existing: $2 ? .ignored : .rejected, configuration: $3)")
    public static func addSearchVector(
        _ name: String,
        sources: [PostgreSQL.Search.Source<Self>],
        ifNotExists: Bool = false,
        configuration: PostgreSQL.Search.Configuration
    ) -> SQL.Expression<()> {
        vector(name, sources: sources, existing: ifNotExists ? .ignored : .rejected, configuration: configuration)
    }

    /// Creates an index of a text search vector column: GIN by default, or GiST.
    public static func index<Value: PostgreSQL.Search.Document>(
        _ method: PostgreSQL.Index = .gin,
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.Columns.Stored<Self, Value>>
    ) -> SQL.Expression<()> {
        let column = columns[keyPath: column].name
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(column)_\(method.rawValue.lowercased())") ON \(Self.self) USING \(raw: method.rawValue) (\(quote: column))"
        )
    }

    @available(*, deprecated, message: "rewrite: index(.gin, name: $0, on: $1)")
    public static func createGINIndex<Value: PostgreSQL.Search.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        index(.gin, name: name, on: column)
    }

    @available(*, deprecated, message: "rewrite: index(.gist, name: $0, on: $1)")
    public static func createGiSTIndex<Value: PostgreSQL.Search.Document>(
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.TableColumn<Self, Value>>
    ) -> SQL.Expression<()> {
        index(.gist, name: name, on: column)
    }
}
