internal import ISO_9075_2
public import SQL

extension PostgreSQL.Subquery {
    public struct Quantified<Value> {
        public let quantifier: Quantifier
        let source: ISO.`9075`.`2`.Fragment

        init(_ quantifier: Quantifier, _ source: ISO.`9075`.`2`.Fragment) {
            self.quantifier = quantifier
            self.source = source
        }
    }
}

extension PostgreSQL.Subquery.Quantified: Sendable {}

extension PostgreSQL.Subquery.Quantified {
    var fragment: ISO.`9075`.`2`.Fragment {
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
        Self(.any, array.fragment)
    }

    public static func all(_ array: some SQL.Query.Expression<PostgreSQL.Array<Value>>) -> Self {
        Self(.all, array.fragment)
    }

    public static func `some`(_ array: some SQL.Query.Expression<PostgreSQL.Array<Value>>) -> Self {
        Self(.some, array.fragment)
    }
}

extension PostgreSQL.Subquery.Quantified: Swift.Equatable where Value: Swift.Equatable {}
extension PostgreSQL.Subquery.Quantified: Swift.Hashable where Value: Swift.Hashable {}
