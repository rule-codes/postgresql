internal import ISO_9075
public import SQL
public import Time

extension SQL.Query.Expression where QueryValue == Time.Instant {
    public func formatted(_ format: String) -> some SQL.Query.Expression<String> {
        SQL.Expression("to_char(\(self), \(bind: format))", as: String.self)
    }

    public func age() -> some SQL.Query.Expression<String> {
        SQL.Expression("age(\(self))", as: String.self)
    }

    public func age(from other: some SQL.Query.Expression<Time.Instant>) -> some SQL.Query.Expression<String> {
        SQL.Expression("age(\(self), \(other))", as: String.self)
    }
}

extension SQL.Query.Expression where QueryValue: Numeric & SQL.Query.Bindable {
    public func formatted(_ format: String) -> some SQL.Query.Expression<String> {
        SQL.Expression("to_char(\(self), \(bind: format))", as: String.self)
    }
}

extension SQL.Query.Expression where QueryValue == Double {
    public func instant() -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self))", as: Time.Instant.self)
    }
}

extension SQL.Query.Expression where QueryValue == String {
    public func date(format: String) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_date(\(self), \(bind: format))", as: Time.Instant.self)
    }

    public func instant(format: String) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self), \(bind: format))", as: Time.Instant.self)
    }

    public func number(format: String) -> some SQL.Query.Expression<Double> {
        SQL.Expression("to_number(\(self), \(bind: format))", as: Double.self)
    }

    public func justified(_ justification: PostgreSQL.Justification) -> some SQL.Query.Expression<String> {
        SQL.Expression("justify_\(raw: justification.rawValue)(\(self))", as: String.self)
    }
}
