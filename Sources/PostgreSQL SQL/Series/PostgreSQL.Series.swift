internal import ISO_9075_Foundation
public import SQL
public import Time

extension PostgreSQL {
    public enum Series {}
}

extension PostgreSQL.Series {
    public static func generate(
        from start: some SQL.QueryExpression<Int>,
        through stop: some SQL.QueryExpression<Int>,
        by step: (some SQL.QueryExpression<Int>)? = Int?.none
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "generate_series(\(([start.queryFragment, stop.queryFragment] + (step.map { [$0.queryFragment] } ?? [])).joined(separator: ", ")))",
            as: Int.self
        )
    }

    public static func generate(
        from start: some SQL.QueryExpression<Time.Instant>,
        through stop: some SQL.QueryExpression<Time.Instant>,
        every interval: String
    ) -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression(
            "generate_series(\(start), \(stop), \(text: interval)::interval)",
            as: Time.Instant.self
        )
    }

    public static func unnest<Source: SQL.QueryExpression>(
        _ array: Source
    ) -> some SQL.QueryExpression<Source.QueryValue.Element> where Source.QueryValue: PostgreSQL.ArrayRepresentable {
        SQL.Expression("unnest(\(array))", as: Source.QueryValue.Element.self)
    }

    public static func subscripts(
        of array: some SQL.QueryExpression<some PostgreSQL.ArrayRepresentable>,
        dimension: Int = 1,
        reversed isReversed: Bool = false
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "generate_subscripts(\(array), \(raw: dimension)\(raw: isReversed ? ", TRUE" : ""))",
            as: Int.self
        )
    }
}
