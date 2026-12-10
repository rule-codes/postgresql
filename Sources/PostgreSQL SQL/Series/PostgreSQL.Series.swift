internal import Cardinal
internal import ISO_9075
public import Order
public import SQL
public import Time

extension PostgreSQL {
    public enum Series {}
}

extension PostgreSQL.Series {
    public static func generate(
        from start: some SQL.Query.Expression<Int>,
        through stop: some SQL.Query.Expression<Int>,
        by step: (some SQL.Query.Expression<Int>)? = Int?.none
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            "generate_series(\(([start.queryFragment, stop.queryFragment] + (step.map { [$0.queryFragment] } ?? [])).joined(separator: ", ")))",
            as: Int.self
        )
    }

    public static func generate(
        from start: some SQL.Query.Expression<Time.Instant>,
        through stop: some SQL.Query.Expression<Time.Instant>,
        every interval: String
    ) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression(
            "generate_series(\(start), \(stop), \(text: interval)::interval)",
            as: Time.Instant.self
        )
    }

    public static func unnest<Source: SQL.Query.Expression>(
        _ array: Source
    ) -> some SQL.Query.Expression<Source.QueryValue.Element> where Source.QueryValue: PostgreSQL.Collection {
        SQL.Expression("unnest(\(array))", as: Source.QueryValue.Element.self)
    }

    public static func subscripts(
        of array: some SQL.Query.Expression<some PostgreSQL.Collection>,
        dimension: Cardinal = 1,
        _ order: Order.Direction = .ascending
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            "generate_subscripts(\(array), \(raw: dimension.description)\(raw: order == .descending ? ", TRUE" : ""))",
            as: Int.self
        )
    }
}
