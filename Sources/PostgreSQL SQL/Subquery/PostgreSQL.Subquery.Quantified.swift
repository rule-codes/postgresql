internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL.Subquery {
    public struct Quantified<Value> {
        public let quantifier: Quantifier
        let source: ISO.`9075`.Fragment

        init(_ quantifier: Quantifier, _ source: ISO.`9075`.Fragment) {
            self.quantifier = quantifier
            self.source = source
        }
    }
}

extension PostgreSQL.Subquery.Quantified: Sendable {}

extension PostgreSQL.Subquery.Quantified {
    var queryFragment: ISO.`9075`.Fragment {
        "\(raw: quantifier.rawValue) (\(source))"
    }
}

extension PostgreSQL.Subquery.Quantified {
    public static func `any`(_ subquery: some SQL.Statement<Value>) -> Self {
        Self(.any, subquery.query)
    }

    public static func all(_ subquery: some SQL.Statement<Value>) -> Self {
        Self(.all, subquery.query)
    }

    public static func `some`(_ subquery: some SQL.Statement<Value>) -> Self {
        Self(.some, subquery.query)
    }
}

extension PostgreSQL.Subquery.Quantified where Value: SQL.Query.Bindable & SQL.Query.Decodable {
    public static func `any`(_ array: some SQL.Query.Expression<PostgreSQL.Array<Value>>) -> Self {
        Self(.any, array.queryFragment)
    }

    public static func all(_ array: some SQL.Query.Expression<PostgreSQL.Array<Value>>) -> Self {
        Self(.all, array.queryFragment)
    }

    public static func `some`(_ array: some SQL.Query.Expression<PostgreSQL.Array<Value>>) -> Self {
        Self(.some, array.queryFragment)
    }
}
