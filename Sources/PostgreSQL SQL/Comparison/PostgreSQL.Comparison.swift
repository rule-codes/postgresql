internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Comparison {}
}

extension PostgreSQL.Comparison {
    public static func greatest<Value>(
        _ first: some SQL.QueryExpression<Value>,
        _ second: some SQL.QueryExpression<Value>,
        _ others: any SQL.QueryExpression<Value>...
    ) -> some SQL.QueryExpression<Value> {
        SQL.Expression(
            "greatest(\(([first.queryFragment, second.queryFragment] + others.map(\.queryFragment)).joined(separator: ", ")))",
            as: Value.self
        )
    }

    public static func least<Value>(
        _ first: some SQL.QueryExpression<Value>,
        _ second: some SQL.QueryExpression<Value>,
        _ others: any SQL.QueryExpression<Value>...
    ) -> some SQL.QueryExpression<Value> {
        SQL.Expression(
            "least(\(([first.queryFragment, second.queryFragment] + others.map(\.queryFragment)).joined(separator: ", ")))",
            as: Value.self
        )
    }

    /// How many of `values` are null: `num_nulls`.
    public static func count<each Value: SQL.QueryExpression>(
        nulls values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "num_nulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

    @available(*, deprecated, renamed: "count(nulls:)")
    public static func numNulls<each Value: SQL.QueryExpression>(
        _ values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        count(nulls: repeat each values)
    }

    /// How many of `values` are not null: `num_nonnulls`.
    public static func count<each Value: SQL.QueryExpression>(
        values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "num_nonnulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

    @available(*, deprecated, renamed: "count(values:)")
    public static func numNonNulls<each Value: SQL.QueryExpression>(
        _ values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        count(values: repeat each values)
    }

    private static func arguments<each Argument: SQL.QueryExpression>(
        _ arguments: repeat each Argument
    ) -> [ISO.`9075`.Fragment] {
        var fragments: [ISO.`9075`.Fragment] = []
        for argument in repeat each arguments {
            fragments.append(argument.queryFragment)
        }
        return fragments
    }
}
