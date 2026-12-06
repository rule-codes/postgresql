public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.Table {
    public static func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).array() }
    }

    public static func array<Value: SQL.Query.Bindable & SQL.Query.Decodable>(
        of expression: (TableColumns) -> some SQL.Query.Expression<Value>,
        filter: (TableColumns) -> some SQL.Query.Expression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).array(filter: filter($0)) }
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

    public static func jsonb<Expression: SQL.Query.Expression, Filter: SQL.Query.Expression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<[Byte]?, Self, ()> {
        Self.all.select().select { _ in expression(columns).jsonb(filter: filter(columns)) }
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
}
