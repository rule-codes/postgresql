public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression {
    /// The values of the group as a JSON array: `json_agg`.
    public func json(
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "json_agg",
            quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    /// The values of the group as a JSONB array: `jsonb_agg`.
    public func jsonb(
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "jsonb_agg",
            quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    /// The value as a JSON or JSONB document: `to_json`, `to_jsonb`.
    public func encoded(as format: PostgreSQL.JSON.Format) -> some SQL.Query.Expression<[Byte]> {
        SQL.Expression("to_\(raw: format.rawValue)(\(self))", as: [Byte].self)
    }

    /// The array as a JSON array: `array_to_json`.
    public func encoded<Element: SQL.Query.Bindable & SQL.Query.Decodable>() -> some SQL.Query.Expression<[Byte]>
    where QueryValue == PostgreSQL.Array<Element> {
        SQL.Expression("array_to_json(\(self))", as: [Byte].self)
    }
}
