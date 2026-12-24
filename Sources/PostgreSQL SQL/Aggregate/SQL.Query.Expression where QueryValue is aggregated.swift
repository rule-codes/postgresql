internal import ISO_9075_2
public import SQL

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable & SQL.Query.Decodable {
    public func array(
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<PostgreSQL.Array<QueryValue>?> {
        SQL.Query.Aggregate<PostgreSQL.Array<QueryValue>?>(
            "array_agg",
            quantifier: quantifier,
            [fragment],
            order: order?.fragment,
            filter: filter?.fragment
        )
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<String?> {
    public func joined(
        _ separator: String = ",",
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<String?> {
        SQL.Query.Aggregate<String?>(
            "string_agg",
            quantifier: quantifier,
            [fragment, "\(bind: separator)"],
            order: order?.fragment,
            filter: filter?.fragment
        )
    }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable {
    @_disfavoredOverload
    public func joined(
        _ separator: String = ",",
        quantifier: SQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<String?> {
        SQL.Query.Aggregate<String?>(
            "string_agg",
            quantifier: quantifier,
            ["CAST(\(self) AS TEXT)", "\(bind: separator)"],
            order: order?.fragment,
            filter: filter?.fragment
        )
    }
}

extension SQL.Query.Expression
where QueryValue: _OptionalPromotable, QueryValue._Optionalized.Wrapped: Numeric {
    public func stddev(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("stddev", [fragment], filter: filter?.fragment)
    }

    public func stddev(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("stddev_\(raw: basis.suffix)", [fragment], filter: filter?.fragment)
    }

    public func variance(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("variance", [fragment], filter: filter?.fragment)
    }

    public func variance(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("var_\(raw: basis.suffix)", [fragment], filter: filter?.fragment)
    }

    public func percentile(
        continuous fraction: Double,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        precondition((0...1).contains(fraction), "percentile_cont takes a fraction between 0 and 1, got \(fraction)")
        return SQL.Query.Aggregate<Double?>(
            "percentile_cont",
            ["\(bind: fraction)"],
            within: fragment,
            filter: filter?.fragment
        )
    }

    public func corr<Other: SQL.Query.Expression>(
        _ other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("corr", [fragment, other.fragment], filter: filter?.fragment)
    }

    public func covariance<Other: SQL.Query.Expression>(
        _ other: Other,
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("covar_\(raw: basis.suffix)", [fragment, other.fragment], filter: filter?.fragment)
    }

    public func regression<Other: SQL.Query.Expression>(
        _ statistic: PostgreSQL.Regression,
        against other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("regr_\(raw: statistic.rawValue)", [fragment, other.fragment], filter: filter?.fragment)
    }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable & _OptionalPromotable {
    public func percentile(
        discrete fraction: Double,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<QueryValue._Optionalized> {
        precondition((0...1).contains(fraction), "percentile_disc takes a fraction between 0 and 1, got \(fraction)")
        return SQL.Query.Aggregate<QueryValue._Optionalized>(
            "percentile_disc",
            ["\(bind: fraction)"],
            within: fragment,
            filter: filter?.fragment
        )
    }

    public func mode(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<QueryValue._Optionalized> {
        SQL.Query.Aggregate<QueryValue._Optionalized>("mode", [], within: fragment, filter: filter?.fragment)
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<Bool?> {
    public func conjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Bool?> {
        SQL.Query.Aggregate<Bool?>("bool_and", [fragment], filter: filter?.fragment)
    }

    public func disjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Bool?> {
        SQL.Query.Aggregate<Bool?>("bool_or", [fragment], filter: filter?.fragment)
    }
}
