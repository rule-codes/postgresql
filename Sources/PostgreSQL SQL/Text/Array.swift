internal import ISO_9075_2
internal import SQL

extension [ISO.`9075`.`2`.Fragment] {
    init<each Value: SQL.Query.Expression>(of values: repeat each Value) {
        self = []
        append(of: repeat each values)
    }

    mutating func append<each Value: SQL.Query.Expression>(of values: repeat each Value) {
        repeat append((each values).fragment)
    }
}
