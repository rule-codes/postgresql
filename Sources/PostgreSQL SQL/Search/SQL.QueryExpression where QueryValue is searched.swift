public import Cardinal
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: PostgreSQL.Search.Document {
    public func matches(_ query: some SQL.Query.Expression<PostgreSQL.Search.Query>) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) @@ \(query))", as: Bool.self)
    }

    public func rank(
        _ query: some SQL.Query.Expression<PostgreSQL.Search.Query>,
        normalization: PostgreSQL.Search.Normalization = []
    ) -> some SQL.Query.Expression<Double> {
        SQL.Expression("ts_rank(\(self), \(query), \(normalization.fragment))", as: Double.self)
    }

    /// How well the document matches `query`, by how close and how many the covers of the query's terms are:
    /// `ts_rank_cd`.
    public func rank(
        covering query: some SQL.Query.Expression<PostgreSQL.Search.Query>,
        normalization: PostgreSQL.Search.Normalization = []
    ) -> some SQL.Query.Expression<Double> {
        SQL.Expression("ts_rank_cd(\(self), \(query), \(normalization.fragment))", as: Double.self)
    }

    public func weighted(_ weight: PostgreSQL.Search.Weight) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("setweight(\(self), \(text: weight.rawValue))", as: QueryValue.self)
    }

    public func stripped() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("strip(\(self))", as: QueryValue.self)
    }

    /// How many lexemes the vector holds: `length`.
    public func lexemes() -> some SQL.Query.Expression<Int?> {
        SQL.Expression("length(\(self))", as: Int?.self)
    }

    public func concatenated(
        with other: some SQL.Query.Expression<some PostgreSQL.Search.Document>
    ) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) || \(other))", as: QueryValue.self)
    }
}

extension SQL.Query.Expression where QueryValue == PostgreSQL.Search.Query {
    public func and(_ other: some SQL.Query.Expression<PostgreSQL.Search.Query>) -> some SQL.Query.Expression<PostgreSQL.Search.Query> {
        SQL.Expression("(\(self) && \(other))", as: PostgreSQL.Search.Query.self)
    }

    public func or(_ other: some SQL.Query.Expression<PostgreSQL.Search.Query>) -> some SQL.Query.Expression<PostgreSQL.Search.Query> {
        SQL.Expression("(\(self) || \(other))", as: PostgreSQL.Search.Query.self)
    }

    public func negated() -> some SQL.Query.Expression<PostgreSQL.Search.Query> {
        SQL.Expression("(!! \(self))", as: PostgreSQL.Search.Query.self)
    }

    /// The query that matches `other` `distance` lexemes after this one: `tsquery_phrase`.
    public func followed(
        by other: some SQL.Query.Expression<PostgreSQL.Search.Query>,
        distance: Cardinal = 1
    ) -> some SQL.Query.Expression<PostgreSQL.Search.Query> {
        SQL.Expression("tsquery_phrase(\(self), \(other), \(raw: distance.description))", as: PostgreSQL.Search.Query.self)
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<String?> {
    public func matches(
        _ query: some SQL.Query.Expression<PostgreSQL.Search.Query>,
        configuration: PostgreSQL.Search.Configuration
    ) -> some SQL.Query.Expression<Bool> {
        SQL.Expression(
            "(to_tsvector(\(configuration.queryFragment), \(self)) @@ \(query))",
            as: Bool.self
        )
    }

    public func headline(
        _ query: some SQL.Query.Expression<PostgreSQL.Search.Query>,
        options: PostgreSQL.Search.Headline = PostgreSQL.Search.Headline(),
        configuration: PostgreSQL.Search.Configuration
    ) -> some SQL.Query.Expression<QueryValue> {
        let options: ISO.`9075`.Fragment = options.text.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression(
            "ts_headline(\(configuration.queryFragment), \(self), \(query)\(options))",
            as: QueryValue.self
        )
    }
}
