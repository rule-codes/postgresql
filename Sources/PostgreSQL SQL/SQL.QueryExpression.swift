public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression {
    public func jsonAgg(
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "json_agg",
            quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func jsonbAgg(
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<[Byte]?> {
        PostgreSQL.Aggregate<[Byte]?>(
            "jsonb_agg",
            quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func toJson() -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression("to_json(\(self))", as: [Byte].self)
    }

    public func toJsonb() -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression("to_jsonb(\(self))", as: [Byte].self)
    }

    public func arrayToJson<Element: SQL.QueryBindable & SQL.QueryDecodable>() -> some SQL.QueryExpression<[Byte]>
    where QueryValue == PostgreSQL.Array<Element> {
        SQL.Expression("array_to_json(\(self))", as: [Byte].self)
    }
}
