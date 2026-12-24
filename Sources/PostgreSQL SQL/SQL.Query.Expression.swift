internal import ISO_9075_2
public import SQL

extension SQL.Query.Expression {
    public func json(
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<PostgreSQL.JSON.Text?> {
        SQL.Query.Aggregate<PostgreSQL.JSON.Text?>(
            "json_agg",
            quantifier: quantifier,
            [fragment],
            order: order?.fragment,
            filter: filter?.fragment
        )
    }

    public func jsonb(
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<PostgreSQL.JSON.Text?> {
        SQL.Query.Aggregate<PostgreSQL.JSON.Text?>(
            "jsonb_agg",
            quantifier: quantifier,
            [fragment],
            order: order?.fragment,
            filter: filter?.fragment
        )
    }

    public func encoded(as format: PostgreSQL.JSON.Format) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression("to_\(raw: format.rawValue)(\(self))", as: PostgreSQL.JSON.Text.self)
    }

    public func encoded<Element: SQL.Query.Bindable & SQL.Query.Decodable>() -> some SQL.Query.Expression<PostgreSQL.JSON.Text>
    where QueryValue == PostgreSQL.Array<Element> {
        SQL.Expression("array_to_json(\(self))", as: PostgreSQL.JSON.Text.self)
    }
}
