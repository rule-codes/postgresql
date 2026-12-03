internal import ISO_9075_Foundation
public import RFC_4122
public import SQL
public import Time

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<IETF.RFC.`4122`.UUID?> {
    public func extractVersion() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("uuid_extract_version(\(self))", as: Int?.self)
    }

    public func extractTimestamp() -> some SQL.QueryExpression<Time.Instant?> {
        SQL.Expression("uuid_extract_timestamp(\(self))", as: Time.Instant?.self)
    }
}
