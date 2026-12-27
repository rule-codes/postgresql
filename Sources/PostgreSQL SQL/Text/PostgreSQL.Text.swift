internal import ISO_9075_2
public import SQL

extension PostgreSQL {
    public enum Text {}
}

extension PostgreSQL.Text {
    public static func chr(_ scalar: Unicode.Scalar) -> some SQL.Query.Expression<String> {
        SQL.Expression("chr(\(raw: String(scalar.value)))", as: String.self)
    }

    public static func concatenate<First: SQL.Query.Expression, each Value: SQL.Query.Expression>(
        separator: some SQL.Query.Expression<String>,
        _ first: First,
        _ others: repeat each Value
    ) -> some SQL.Query.Expression<String> {
        let arguments = [separator.fragment, first.fragment] + [ISO.`9075`.`2`.Fragment](of: repeat each others)
        return SQL.Expression("concat_ws(\(arguments.joined(separator: ", ")))", as: String.self)
    }

    public static func format<each Argument: SQL.Query.Expression>(
        _ template: some SQL.Query.Expression<String>,
        _ arguments: repeat each Argument
    ) -> some SQL.Query.Expression<String> {
        let fragments = [template.fragment] + [ISO.`9075`.`2`.Fragment](of: repeat each arguments)
        return SQL.Expression("format(\(fragments.joined(separator: ", ")))", as: String.self)
    }
}
