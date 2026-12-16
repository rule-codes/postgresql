internal import ISO_9075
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
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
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
            [queryFragment, "\(bind: separator)"],
            order: order?.queryFragment,
            filter: filter?.queryFragment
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
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.Query.Expression
where QueryValue: _OptionalPromotable, QueryValue._Optionalized.Wrapped: Numeric {
    public func stddev(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("stddev", [queryFragment], filter: filter?.queryFragment)
    }

    public func stddev(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("stddev_\(raw: basis.suffix)", [queryFragment], filter: filter?.queryFragment)
    }

    public func variance(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("variance", [queryFragment], filter: filter?.queryFragment)
    }

    public func variance(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        SQL.Query.Aggregate<Double?>("var_\(raw: basis.suffix)", [queryFragment], filter: filter?.queryFragment)
    }

    public func percentile(
        continuous fraction: Double,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?> {
        precondition((0...1).contains(fraction), "percentile_cont takes a fraction between 0 and 1, got \(fraction)")
        return SQL.Query.Aggregate<Double?>(
            "percentile_cont",
            ["\(bind: fraction)"],
            within: queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func corr<Other: SQL.Query.Expression>(
        _ other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("corr", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func covariance<Other: SQL.Query.Expression>(
        _ other: Other,
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("covar_\(raw: basis.suffix)", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func regression<Other: SQL.Query.Expression>(
        _ statistic: PostgreSQL.Regression,
        against other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        SQL.Query.Aggregate<Double?>("regr_\(raw: statistic.rawValue)", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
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
            within: queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func mode(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<QueryValue._Optionalized> {
        SQL.Query.Aggregate<QueryValue._Optionalized>("mode", [], within: queryFragment, filter: filter?.queryFragment)
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<Bool?> {
    public func conjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Bool?> {
        SQL.Query.Aggregate<Bool?>("bool_and", [queryFragment], filter: filter?.queryFragment)
    }

    public func disjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> SQL.Query.Aggregate<Bool?> {
        SQL.Query.Aggregate<Bool?>("bool_or", [queryFragment], filter: filter?.queryFragment)
    }
}
