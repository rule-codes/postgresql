internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Search {}

    @available(*, deprecated, renamed: "Search")
    public typealias TextSearch = Search
}

extension PostgreSQL.Search {
    public static func vector(
        _ text: some SQL.Query.Expression<some _OptionalPromotable<String?>>,
        configuration: Configuration
    ) -> some SQL.Query.Expression<Vector> {
        SQL.Expression("to_tsvector(\(configuration.queryFragment), \(text))", as: Vector.self)
    }

    public static func query(
        _ text: some SQL.Query.Expression<some _OptionalPromotable<String?>>,
        syntax: Syntax = .web,
        configuration: Configuration
    ) -> some SQL.Query.Expression<Query> {
        SQL.Expression("\(raw: syntax.rawValue)(\(configuration.queryFragment), \(text))", as: Query.self)
    }
}
