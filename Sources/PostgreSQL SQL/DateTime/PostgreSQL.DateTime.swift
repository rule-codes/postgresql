public import SQL
public import Time

extension PostgreSQL {
    public enum DateTime {}
}

extension PostgreSQL.DateTime {
    public static func now() -> some SQL.QueryExpression<Time.Instant> {
        SQL.Expression("now()", as: Time.Instant.self)
    }
}
