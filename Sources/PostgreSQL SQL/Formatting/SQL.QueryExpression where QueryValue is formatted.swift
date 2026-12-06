internal import ISO_9075_Foundation
public import SQL
public import Time

extension SQL.Query.Expression where QueryValue == Time.Instant {
    /// The value as text in `format`: `to_char`.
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
    /// The value as text in `format`: `to_char`.
    public func formatted(_ format: String) -> some SQL.Query.Expression<String> {
        SQL.Expression("to_char(\(self), \(bind: format))", as: String.self)
    }
}

extension SQL.Query.Expression where QueryValue == Double {
    /// The instant that this many seconds after the Unix epoch is: `to_timestamp`.
    public func instant() -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self))", as: Time.Instant.self)
    }
}

extension SQL.Query.Expression where QueryValue == String {
    /// The date that the text names in `format`: `to_date`.
    public func date(format: String) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_date(\(self), \(bind: format))", as: Time.Instant.self)
    }

    /// The instant that the text names in `format`: `to_timestamp`.
    public func instant(format: String) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("to_timestamp(\(self), \(bind: format))", as: Time.Instant.self)
    }

    /// The number that the text names in `format`: `to_number`.
    public func number(format: String) -> some SQL.Query.Expression<Double> {
        SQL.Expression("to_number(\(self), \(bind: format))", as: Double.self)
    }

    /// The interval with its days, its hours, or both moved into the next larger unit: `justify_days`,
    /// `justify_hours`, `justify_interval`.
    public func justified(_ justification: PostgreSQL.Justification) -> some SQL.Query.Expression<String> {
        SQL.Expression("justify_\(raw: justification.rawValue)(\(self))", as: String.self)
    }
}
