internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Comparison {}
}

extension PostgreSQL.Comparison {
    public static func greatest<Value, each Other: SQL.QueryExpression>(
        _ first: some SQL.QueryExpression<Value>,
        _ second: some SQL.QueryExpression<Value>,
        _ others: repeat each Other
    ) -> some SQL.QueryExpression<Value> where repeat (each Other).QueryValue == Value {
        SQL.Expression(
            "greatest(\(([first.queryFragment, second.queryFragment] + arguments(repeat each others)).joined(separator: ", ")))",
            as: Value.self
        )
    }

    public static func least<Value, each Other: SQL.QueryExpression>(
        _ first: some SQL.QueryExpression<Value>,
        _ second: some SQL.QueryExpression<Value>,
        _ others: repeat each Other
    ) -> some SQL.QueryExpression<Value> where repeat (each Other).QueryValue == Value {
        SQL.Expression(
            "least(\(([first.queryFragment, second.queryFragment] + arguments(repeat each others)).joined(separator: ", ")))",
            as: Value.self
        )
    }

    public static func numNulls<each Value: SQL.QueryExpression>(
        _ values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "num_nulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

    public static func numNonNulls<each Value: SQL.QueryExpression>(
        _ values: repeat each Value
    ) -> some SQL.QueryExpression<Int> {
        SQL.Expression(
            "num_nonnulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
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
