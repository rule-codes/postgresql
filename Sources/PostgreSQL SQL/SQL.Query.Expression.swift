public import Byte
internal import ISO_9075
public import SQL

extension SQL.Query.Expression {
    public func json(
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<[Byte]?> {
        SQL.Query.Aggregate<[Byte]?>(
            "json_agg",
            quantifier: quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func jsonb(
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<[Byte]?> {
        SQL.Query.Aggregate<[Byte]?>(
            "jsonb_agg",
            quantifier: quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func encoded(as format: PostgreSQL.JSON.Format) -> some SQL.Query.Expression<[Byte]> {
        SQL.Expression("to_\(raw: format.rawValue)(\(self))", as: [Byte].self)
    }

    public func encoded<Element: SQL.Query.Bindable & SQL.Query.Decodable>() -> some SQL.Query.Expression<[Byte]>
    where QueryValue == PostgreSQL.Array<Element> {
        SQL.Expression("array_to_json(\(self))", as: [Byte].self)
    }
}
