internal import ISO_9075_Foundation
public import SQL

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
