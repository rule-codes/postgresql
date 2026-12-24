internal import ISO_9075_2
public import SQL

extension PostgreSQL {
    public enum Text {}
}

extension PostgreSQL.Text {
    public static func chr(_ scalar: Unicode.Scalar) -> some SQL.Query.Expression<String> {
        SQL.Expression("chr(\(raw: String(scalar.value)))", as: String.self)
    }

    public static func concatenate<each Value: SQL.Query.Expression>(
        separator: some SQL.Query.Expression<String>,
        _ values: repeat each Value
    ) -> some SQL.Query.Expression<String> {
        var arguments: [ISO.`9075`.`2`.Fragment] = [separator.fragment]
        for value in repeat each values {
            arguments.append(value.fragment)
        }
        precondition(arguments.count > 1, "concat_ws needs at least one value after the separator")
        return SQL.Expression("concat_ws(\(arguments.joined(separator: ", ")))", as: String.self)
    }

    public static func format<each Argument: SQL.Query.Expression>(
        _ template: some SQL.Query.Expression<String>,
        _ arguments: repeat each Argument
    ) -> some SQL.Query.Expression<String> {
        var fragments: [ISO.`9075`.`2`.Fragment] = [template.fragment]
        for argument in repeat each arguments {
            fragments.append(argument.fragment)
        }
        return SQL.Expression("format(\(fragments.joined(separator: ", ")))", as: String.self)
    }
}
