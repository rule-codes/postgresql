internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: SQL.QueryBindable & SQL.QueryDecodable {
    public func arrayAgg(
        distinct isDistinct: Bool = false,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<PostgreSQL.Array<QueryValue>?> {
        PostgreSQL.Aggregate<PostgreSQL.Array<QueryValue>?>(
            "array_agg",
            distinct: isDistinct,
            [queryFragment],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func stringAgg(
        _ separator: String = ",",
        distinct isDistinct: Bool = false,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<String?> {
        PostgreSQL.Aggregate<String?>(
            "string_agg",
            distinct: isDistinct,
            [queryFragment, "\(bind: separator)"],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.QueryExpression where QueryValue: SQL.QueryBindable {
    @_disfavoredOverload
    public func stringAgg(
        _ separator: String = ",",
        distinct isDistinct: Bool = false,
        order: (some SQL.QueryExpression)? = Bool?.none,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<String?> {
        PostgreSQL.Aggregate<String?>(
            "string_agg",
            distinct: isDistinct,
            ["CAST(\(self) AS TEXT)", "\(bind: separator)"],
            order: order?.queryFragment,
            filter: filter?.queryFragment
        )
    }
}

extension SQL.QueryExpression
where QueryValue: _OptionalPromotable, QueryValue._Optionalized.Wrapped: Numeric {
    public func stddev(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("stddev", [queryFragment], filter: filter?.queryFragment)
    }

    public func stddevPop(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("stddev_pop", [queryFragment], filter: filter?.queryFragment)
    }

    public func stddevSamp(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("stddev_samp", [queryFragment], filter: filter?.queryFragment)
    }

    public func variance(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("variance", [queryFragment], filter: filter?.queryFragment)
    }

    public func varPop(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("var_pop", [queryFragment], filter: filter?.queryFragment)
    }

    public func varSamp(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        PostgreSQL.Aggregate<Double?>("var_samp", [queryFragment], filter: filter?.queryFragment)
    }

    public func percentileCont(
        _ fraction: Double,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?> {
        precondition((0...1).contains(fraction), "percentile_cont takes a fraction between 0 and 1, got \(fraction)")
        return PostgreSQL.Aggregate<Double?>(
            "percentile_cont",
            ["\(bind: fraction)"],
            within: queryFragment,
            filter: filter?.queryFragment
        )
    }

    public func corr<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("corr", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func covarPop<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("covar_pop", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func covarSamp<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("covar_samp", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func regrSlope<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("regr_slope", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func regrIntercept<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("regr_intercept", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }

    public func regrR2<Other: SQL.QueryExpression>(
        _ other: Other,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Double?>
    where Other.QueryValue: _OptionalPromotable, Other.QueryValue._Optionalized.Wrapped: Numeric {
        PostgreSQL.Aggregate<Double?>("regr_r2", [queryFragment, other.queryFragment], filter: filter?.queryFragment)
    }
}

extension SQL.QueryExpression where QueryValue: SQL.QueryBindable & _OptionalPromotable {
    public func percentileDisc(
        _ fraction: Double,
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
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
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<QueryValue._Optionalized> {
        PostgreSQL.Aggregate<QueryValue._Optionalized>("mode", [], within: queryFragment, filter: filter?.queryFragment)
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<Bool?> {
    public func boolAnd(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Bool?> {
        PostgreSQL.Aggregate<Bool?>("bool_and", [queryFragment], filter: filter?.queryFragment)
    }

    public func boolOr(
        filter: (some SQL.QueryExpression<Bool>)? = Bool?.none
    ) -> PostgreSQL.Aggregate<Bool?> {
        PostgreSQL.Aggregate<Bool?>("bool_or", [queryFragment], filter: filter?.queryFragment)
    }
}

extension SQL.Table {
    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).arrayAgg() }
    }

    public static func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, Self, ()> {
        select { expression($0).arrayAgg(filter: filter($0)) }
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public static func stddev<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public static func variance<Value: _OptionalPromotable>(
        of expression: (TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, Self, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }
}

extension SQL.Where {
    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).arrayAgg() }
    }

    public func arrayAgg<Value: SQL.QueryBindable & SQL.QueryDecodable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<PostgreSQL.Array<Value>?, From, ()> {
        select { expression($0).arrayAgg(filter: filter($0)) }
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev() }
    }

    public func stddev<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).stddev(filter: filter($0)) }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance() }
    }

    public func variance<Value: _OptionalPromotable>(
        of expression: (From.TableColumns) -> some SQL.QueryExpression<Value>,
        filter: (From.TableColumns) -> some SQL.QueryExpression<Bool>
    ) -> SQL.Select<Double?, From, ()>
    where Value._Optionalized.Wrapped: Numeric {
        select { expression($0).variance(filter: filter($0)) }
    }
}
