internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Comparison {}
}

extension PostgreSQL.Comparison {
    /// The largest of the values, nulls ignored: `greatest`.
    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second))", as: Value.self)
    }

    /// The largest of the values, nulls ignored: `greatest`.
    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second), \(third))", as: Value.self)
    }

    /// The largest of the values, nulls ignored: `greatest`.
    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>,
        _ fourth: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second), \(third), \(fourth))", as: Value.self)
    }

    /// The smallest of the values, nulls ignored: `least`.
    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second))", as: Value.self)
    }

    /// The smallest of the values, nulls ignored: `least`.
    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second), \(third))", as: Value.self)
    }

    /// The smallest of the values, nulls ignored: `least`.
    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>,
        _ fourth: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second), \(third), \(fourth))", as: Value.self)
    }

    /// How many of `values` are null: `num_nulls`.
    public static func count<each Value: SQL.Query.Expression>(
        nulls values: repeat each Value
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            "num_nulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

    /// How many of `values` are not null: `num_nonnulls`.
    public static func count<each Value: SQL.Query.Expression>(
        values: repeat each Value
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            "num_nonnulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

    private static func arguments<each Argument: SQL.Query.Expression>(
        _ arguments: repeat each Argument
    ) -> [ISO.`9075`.Fragment] {
        var fragments: [ISO.`9075`.Fragment] = []
        for argument in repeat each arguments {
            fragments.append(argument.queryFragment)
        }
        return fragments
    }
}
