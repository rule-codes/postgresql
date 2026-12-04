internal import ISO_9075_Foundation
public import Cardinal
public import SQL

extension SQL.QueryExpression where QueryValue: PostgreSQL.Search.Document {
    public func matches(_ query: some SQL.QueryExpression<PostgreSQL.Search.Query>) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) @@ \(query))", as: Bool.self)
    }

    public func rank(
        _ query: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        normalization: PostgreSQL.Search.Normalization = []
    ) -> some SQL.QueryExpression<Double> {
        SQL.Expression("ts_rank(\(self), \(query), \(normalization.fragment))", as: Double.self)
    }

    /// How well the document matches `query`, by how close and how many the covers of the query's terms are:
    /// `ts_rank_cd`.
    public func rank(
        covering query: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        normalization: PostgreSQL.Search.Normalization = []
    ) -> some SQL.QueryExpression<Double> {
        SQL.Expression("ts_rank_cd(\(self), \(query), \(normalization.fragment))", as: Double.self)
    }

    @available(*, deprecated, renamed: "rank(covering:normalization:)")
    public func coverDensityRank(
        _ query: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        normalization: PostgreSQL.Search.Normalization = []
    ) -> some SQL.QueryExpression<Double> {
        rank(covering: query, normalization: normalization)
    }

    public func weighted(_ weight: PostgreSQL.Search.Weight) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("setweight(\(self), \(text: weight.rawValue))", as: QueryValue.self)
    }

    public func stripped() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("strip(\(self))", as: QueryValue.self)
    }

    /// How many lexemes the vector holds: `length`.
    public func lexemes() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("length(\(self))", as: Int?.self)
    }

    @available(*, deprecated, renamed: "lexemes()")
    public func lexemeCount() -> some SQL.QueryExpression<Int?> {
        lexemes()
    }

    public func concatenated(
        with other: some SQL.QueryExpression<some PostgreSQL.Search.Document>
    ) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) || \(other))", as: QueryValue.self)
    }
}

extension SQL.QueryExpression where QueryValue == PostgreSQL.Search.Query {
    public func and(_ other: some SQL.QueryExpression<PostgreSQL.Search.Query>) -> some SQL.QueryExpression<PostgreSQL.Search.Query> {
        SQL.Expression("(\(self) && \(other))", as: PostgreSQL.Search.Query.self)
    }

    public func or(_ other: some SQL.QueryExpression<PostgreSQL.Search.Query>) -> some SQL.QueryExpression<PostgreSQL.Search.Query> {
        SQL.Expression("(\(self) || \(other))", as: PostgreSQL.Search.Query.self)
    }

    public func negated() -> some SQL.QueryExpression<PostgreSQL.Search.Query> {
        SQL.Expression("(!! \(self))", as: PostgreSQL.Search.Query.self)
    }

    /// The query that matches `other` `distance` lexemes after this one: `tsquery_phrase`.
    public func followed(
        by other: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        distance: Cardinal = 1
    ) -> some SQL.QueryExpression<PostgreSQL.Search.Query> {
        SQL.Expression("tsquery_phrase(\(self), \(other), \(raw: distance.description))", as: PostgreSQL.Search.Query.self)
    }

    // swift-linter:disable:next int public parameter
    // REASON: the deprecated forwarder keeps the old Int signature; followed(by:distance: Cardinal) replaces it.
    @available(*, deprecated, message: "rewrite: followed(by: $0, distance: Cardinal(UInt($1)))")
    @_disfavoredOverload
    public func followed(
        by other: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        distance: Int
    ) -> some SQL.QueryExpression<PostgreSQL.Search.Query> {
        precondition(distance >= 0, "a phrase distance must not be negative, got \(distance)")
        return followed(by: other, distance: Cardinal(UInt(distance)))
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func matches(
        _ query: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        configuration: PostgreSQL.Search.Configuration
    ) -> some SQL.QueryExpression<Bool> {
        SQL.Expression(
            "(to_tsvector(\(configuration.queryFragment), \(self)) @@ \(query))",
            as: Bool.self
        )
    }

    public func headline(
        _ query: some SQL.QueryExpression<PostgreSQL.Search.Query>,
        options: PostgreSQL.Search.Headline = PostgreSQL.Search.Headline(),
        configuration: PostgreSQL.Search.Configuration
    ) -> some SQL.QueryExpression<QueryValue> {
        let options: ISO.`9075`.Fragment = options.text.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression(
            "ts_headline(\(configuration.queryFragment), \(self), \(query)\(options))",
            as: QueryValue.self
        )
    }
}
