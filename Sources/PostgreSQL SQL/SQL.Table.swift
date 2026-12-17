internal import ISO_9075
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
    ) -> SQL.Select<PostgreSQL.JSON.Text?, Self, ()> {
        Self.all.select().select { _ in expression(columns).jsonb() }
    }

    public static func jsonb<Expression: SQL.Query.Expression, Filter: SQL.Query.Expression<Bool>>(
        of expression: (TableColumns) -> Expression,
        filter: (TableColumns) -> Filter
    ) -> SQL.Select<PostgreSQL.JSON.Text?, Self, ()> {
        Self.all.select().select { _ in expression(columns).jsonb(filter: filter(columns)) }
    }

    public static func index<Value: PostgreSQL.JSON.Document>(
        _ method: PostgreSQL.Index = .gin,
        name: String? = nil,
        on column: KeyPath<TableColumns, SQL.Columns.Stored<Self, Value>>,
        operators: PostgreSQL.JSON.Operators = .jsonb
    ) -> SQL.Expression<()> {
        let columnName = columns[keyPath: column].name
        let suffix: ISO.`9075`.Fragment = method == .gin ? operators.suffix : ""
        return SQL.Expression(
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(method.rawValue.lowercased())") ON \(Self.self) USING \(raw: method.rawValue) (\(quote: columnName)\(suffix))"
        )
    }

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
            "CREATE INDEX \(quote: name ?? "idx_\(tableName)_\(columnName)_\(path.joined(separator: "_"))_\(method.rawValue.lowercased())") ON \(Self.self) USING \(raw: method.rawValue) ((\(quote: columnName) #> \(PostgreSQL.JSON.textArrayLiteral(path)))\(suffix))"
        )
    }
}

extension SQL.Table {
    public static func vector(
        _ name: String,
        sources: [PostgreSQL.Search.Source<Self>],
        existing: PostgreSQL.Handling = .rejected,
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

    public static func index(
        _ method: PostgreSQL.Index = .gin,
        name: String? = nil,
        searching column: KeyPath<TableColumns, SQL.Columns.Stored<Self, String>>,
        configuration: PostgreSQL.Search.Configuration
    ) -> SQL.Expression<()> {
        let column = columns[keyPath: column].name
        let index = name ?? "idx_\(tableName)_\(column)_\(configuration.name)_\(method.rawValue.lowercased())"
        return SQL.Expression(
            "CREATE INDEX \(quote: index) ON \(Self.self) USING \(raw: method.rawValue) (\(configuration.vector("\(quote: column)")))"
        )
    }
}
