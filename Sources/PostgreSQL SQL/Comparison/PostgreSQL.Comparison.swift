internal import ISO_9075_2
public import SQL

extension PostgreSQL {
    public enum Comparison {}
}

extension PostgreSQL.Comparison {
    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second))", as: Value.self)
    }

    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second), \(third))", as: Value.self)
    }

    public static func greatest<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>,
        _ fourth: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("greatest(\(first), \(second), \(third), \(fourth))", as: Value.self)
    }

    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second))", as: Value.self)
    }

    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second), \(third))", as: Value.self)
    }

    public static func least<Value>(
        _ first: some SQL.Query.Expression<Value>,
        _ second: some SQL.Query.Expression<Value>,
        _ third: some SQL.Query.Expression<Value>,
        _ fourth: some SQL.Query.Expression<Value>
    ) -> some SQL.Query.Expression<Value> {
        SQL.Expression("least(\(first), \(second), \(third), \(fourth))", as: Value.self)
    }

    public static func count<each Value: SQL.Query.Expression>(
        nulls values: repeat each Value
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            "num_nulls(\(arguments(repeat each values).joined(separator: ", ")))",
            as: Int.self
        )
    }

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
    ) -> [ISO.`9075`.`2`.Fragment] {
        var fragments: [ISO.`9075`.`2`.Fragment] = []
        for argument in repeat each arguments {
            fragments.append(argument.fragment)
        }
        return fragments
    }
}
