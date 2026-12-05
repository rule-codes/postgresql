internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: SQL.Query.Representable {
    public func eq(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared("=", other)
    }

    public func neq(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared("<>", other)
    }

    public func lt(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared("<", other)
    }

    public func gt(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared(">", other)
    }

    public func lte(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared("<=", other)
    }

    public func gte(_ other: PostgreSQL.Subquery.Quantified<QueryValue>) -> some SQL.Query.Expression<Bool> {
        compared(">=", other)
    }

    private func compared(
        _ comparison: String,
        _ other: PostgreSQL.Subquery.Quantified<QueryValue>
    ) -> SQL.Expression<Bool> {
        SQL.Expression("(\(self)) \(raw: comparison) \(other.queryFragment)", as: Bool.self)
    }
}
