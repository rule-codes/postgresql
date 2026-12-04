internal import ISO_9075_Foundation
public import SQL
public import Time

extension SQL.QueryExpression where QueryValue == Time.Instant {
    public func toChar(_ format: String) -> some SQL.QueryExpression<String> {
        SQL.Expression("to_char(\(self), \(bind: format))", as: String.self)
    }

    public func age() -> some SQL.QueryExpression<String> {
        SQL.Expression("age(\(self))", as: String.self)
    }

    public func age(from other: some SQL.QueryExpression<Time.Instant>) -> some SQL.QueryExpression<String> {
        SQL.Expression("age(\(self), \(other))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue: Numeric & SQL.QueryBindable {
    public func toChar(_ format: String) -> some SQL.QueryExpression<String> {
        SQL.Expression("to_char(\(self), \(bind: format))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue == Double {
    public func toTimestamp() -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self))", as: Time.Instant.self)
    }
}

extension SQL.QueryExpression where QueryValue == String {
    public func toDate(format: String) -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression("to_date(\(self), \(bind: format))", as: Time.Instant.self)
    }

    public func toTimestamp(format: String) -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self), \(bind: format))", as: Time.Instant.self)
    }

    public func toNumber(format: String) -> some SQL.QueryExpression<Double> {
        SQL.Expression("to_number(\(self), \(bind: format))", as: Double.self)
    }

    public func justifyDays() -> some SQL.QueryExpression<String> {
        SQL.Expression("justify_days(\(self))", as: String.self)
    }

    public func justifyHours() -> some SQL.QueryExpression<String> {
        SQL.Expression("justify_hours(\(self))", as: String.self)
    }

    public func justifyInterval() -> some SQL.QueryExpression<String> {
        SQL.Expression("justify_interval(\(self))", as: String.self)
    }
}
