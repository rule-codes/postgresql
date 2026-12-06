internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable & SQL.Query.Decodable {
    /// The values of the group as an array: `array_agg`.
    public func array(
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<PostgreSQL.Array<QueryValue>?> {
        PostgreSQL.Aggregate<PostgreSQL.Array<QueryValue>?>(
            "array_agg",
            quantifier,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<String?> {
    /// The values of the group as text, joined by `separator`: `string_agg`.
    public func joined(
        _ separator: String = ",",
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<String?> {
        PostgreSQL.Aggregate<String?>(
            "string_agg",
            quantifier,
            [queryFragment, "\(bind: separator)"],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable {
    /// The values of the group as text, joined by `separator`: `string_agg`.
    @_disfavoredOverload
    public func joined(
        _ separator: String = ",",
        _ quantifier: PostgreSQL.Quantifier = .all,
        order: (some SQL.Query.Expression)? = Bool?.none,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<String?> {
        PostgreSQL.Aggregate<String?>(
            "string_agg",
            quantifier,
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
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("stddev", [queryFragment], filter: filter?.queryFragment)
    }

    /// The standard deviation of the group, of a population or of a sample: `stddev_pop`, `stddev_samp`.
    public func stddev(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("stddev_\(basis.suffix)", [queryFragment], filter: filter?.queryFragment)
    }

    public func variance(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("variance", [queryFragment], filter: filter?.queryFragment)
    }

    /// The variance of the group, of a population or of a sample: `var_pop`, `var_samp`.
    public func variance(
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("var_\(basis.suffix)", [queryFragment], filter: filter?.queryFragment)
    }

    /// The value at `fraction` of the ordered group, interpolated between the two nearest values:
    /// `percentile_cont`.
    public func percentile(
        continuous fraction: Double,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        precondition((0...1).contains(fraction), "percentile_cont takes a fraction between 0 and 1, got \(fraction)")
        return PostgreSQL.Aggregate<Double?>(
            "percentile_cont",
            ["\(bind: fraction)"],
            within: queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func corr<Other: SQL.Query.Expression>(
        _ other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("corr", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    /// The covariance of this value and `other` in the group, of a population or of a sample: `covar_pop`,
    /// `covar_samp`.
    public func covariance<Other: SQL.Query.Expression>(
        _ other: Other,
        _ basis: PostgreSQL.Basis,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("covar_\(basis.suffix)", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    /// A statistic of the least-squares line fitted to this value, the dependent one, against `other`, the
    /// independent one, in the group: `regr_slope`, `regr_intercept`, `regr_r2`.
    public func regression<Other: SQL.Query.Expression>(
        _ statistic: PostgreSQL.Regression,
        against other: Other,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("regr_\(statistic.rawValue)", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }
}

extension SQL.Query.Expression where QueryValue: SQL.Query.Bindable & _OptionalPromotable {
    /// The first value of the ordered group at or past `fraction` of it: `percentile_disc`.
    public func percentile(
        discrete fraction: Double,
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<QueryValue._Optionalized> {
        precondition((0...1).contains(fraction), "percentile_disc takes a fraction between 0 and 1, got \(fraction)")
        return PostgreSQL.Aggregate<QueryValue._Optionalized>(
            "percentile_disc",
            ["\(bind: fraction)"],
            within: queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func mode(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<QueryValue._Optionalized> {
        PostgreSQL.Aggregate<QueryValue._Optionalized>("mode", [], within: queryFragment, filter: filter?.queryFragment)
    }
}

extension SQL.Query.Expression where QueryValue: _OptionalPromotable<Bool?> {
    /// Whether every value of the group is true: `bool_and`.
    public func conjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Bool?> {
        PostgreSQL.Aggregate<Bool?>("bool_and", [queryFragment], filter: filter?.queryFragment)
    }

    /// Whether at least one value of the group is true: `bool_or`.
    public func disjunction(
        filter: (some SQL.Query.Expression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Bool?> {
        PostgreSQL.Aggregate<Bool?>("bool_or", [queryFragment], filter: filter?.queryFragment)
    }
}
