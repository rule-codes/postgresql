public import IETF_RFC_4122
internal import ISO_9075_Foundation
public import SQL
public import Time

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<IETF.RFC.`4122`.UUID?> {
    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's uuid_extract_version.
    public func extractVersion() -> some SQL.Query.Expression<Int?> {
        SQL.Expression("uuid_extract_version(\(self))", as: Int?.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's uuid_extract_timestamp.
    public func extractTimestamp() -> some SQL.Query.Expression<Time.Instant?> {
        SQL.Expression("uuid_extract_timestamp(\(self))", as: Time.Instant?.self)
    }
}
