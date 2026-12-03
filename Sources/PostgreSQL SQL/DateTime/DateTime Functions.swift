internal import ISO_9075_Foundation
public import SQL
public import Time

extension SQL.QueryExpression where QueryValue == Time.Instant {
    public func extract<Value>(_ field: PostgreSQL.DateTime.Field<Value>) -> some SQL.QueryExpression<Value> {
        SQL.Expression("EXTRACT(\(raw: field.name) FROM \(self))", as: Value.self)
    }

    public func dateTrunc(_ precision: PostgreSQL.DateTime.Precision) -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression("DATE_TRUNC(\(text: precision.rawValue), \(self))", as: Time.Instant.self)
    }
}
