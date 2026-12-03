internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: PostgreSQL.TextSearch.Document {
    public func matches(_ query: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) @@ \(query))", as: Bool.self)
    }

    public func rank(
        _ query: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>,
        normalization: PostgreSQL.TextSearch.Normalization = []
    ) -> some SQL.QueryExpression<Double> {
        SQL.Expression("ts_rank(\(self), \(query), \(raw: normalization.rawValue))", as: Double.self)
    }

    public func coverDensityRank(
        _ query: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>,
        normalization: PostgreSQL.TextSearch.Normalization = []
    ) -> some SQL.QueryExpression<Double> {
        SQL.Expression("ts_rank_cd(\(self), \(query), \(raw: normalization.rawValue))", as: Double.self)
    }

    public func weighted(_ weight: PostgreSQL.TextSearch.Weight) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("setweight(\(self), \(text: weight.rawValue))", as: QueryValue.self)
    }

    public func stripped() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("strip(\(self))", as: QueryValue.self)
    }

    public func lexemeCount() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("length(\(self))", as: Int?.self)
    }

    public func concatenated(
        with other: some SQL.QueryExpression<some PostgreSQL.TextSearch.Document>
    ) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) || \(other))", as: QueryValue.self)
    }
}

extension SQL.QueryExpression where QueryValue == PostgreSQL.TextSearch.Query {
    public func and(_ other: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>) -> some SQL.QueryExpression<PostgreSQL.TextSearch.Query> {
        SQL.Expression("(\(self) && \(other))", as: PostgreSQL.TextSearch.Query.self)
    }

    public func or(_ other: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>) -> some SQL.QueryExpression<PostgreSQL.TextSearch.Query> {
        SQL.Expression("(\(self) || \(other))", as: PostgreSQL.TextSearch.Query.self)
    }

    public func negated() -> some SQL.QueryExpression<PostgreSQL.TextSearch.Query> {
        SQL.Expression("(!! \(self))", as: PostgreSQL.TextSearch.Query.self)
    }

    public func followed(
        by other: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>,
        distance: Int = 1
    ) -> some SQL.QueryExpression<PostgreSQL.TextSearch.Query> {
        precondition(distance >= 0, "a phrase distance must not be negative, got \(distance)")
        return SQL.Expression("tsquery_phrase(\(self), \(other), \(raw: distance))", as: PostgreSQL.TextSearch.Query.self)
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func matches(
        _ query: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>,
        configuration: PostgreSQL.TextSearch.Configuration
    ) -> some SQL.QueryExpression<Bool> {
        SQL.Expression(
            "(to_tsvector(\(configuration.queryFragment), \(self)) @@ \(query))",
            as: Bool.self
        )
    }

    public func headline(
        _ query: some SQL.QueryExpression<PostgreSQL.TextSearch.Query>,
        options: PostgreSQL.TextSearch.Headline = PostgreSQL.TextSearch.Headline(),
        configuration: PostgreSQL.TextSearch.Configuration
    ) -> some SQL.QueryExpression<QueryValue> {
        let options: ISO.`9075`.Fragment = options.text.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression(
            "ts_headline(\(configuration.queryFragment), \(self), \(query)\(options))",
            as: QueryValue.self
        )
    }
}
