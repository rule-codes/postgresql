internal import ISO_9075_Foundation
public import SQL
public import Time

extension SQL.Query.Expression where QueryValue == Time.Instant {
    public func extract<Value>(_ field: PostgreSQL.Timestamp.Field<Value>) -> some SQL.Query.Expression<Value> {
        SQL.Expression("EXTRACT(\(raw: field.name) FROM \(self))", as: Value.self)
    }

    /// The instant truncated to the precision: PostgreSQL's `date_trunc`.
    public func truncated(to precision: PostgreSQL.Timestamp.Precision) -> some SQL.Query.Expression<Time.Instant> {
        SQL.Expression("DATE_TRUNC(\(text: precision.rawValue), \(self))", as: Time.Instant.self)
    }
}
