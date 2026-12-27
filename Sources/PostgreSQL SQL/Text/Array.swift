internal import ISO_9075_2
internal import SQL

extension [ISO.`9075`.`2`.Fragment] {
    init<each Value: SQL.Query.Expression>(of values: repeat each Value) {
        self = []
        repeat append((each values).fragment)
    }
}
