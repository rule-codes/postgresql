public import Cardinal
public import Difference
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: FloatingPoint & SQL.Query.Bindable {
    public func ceil() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("ceil(\(self))", as: QueryValue.self)
    }

    public func ceiling() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("ceiling(\(self))", as: QueryValue.self)
    }

    public func floor() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("floor(\(self))", as: QueryValue.self)
    }

    public func trunc() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("trunc(\(self))", as: QueryValue.self)
    }

    public func trunc(decimalPlaces: Difference) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("trunc(\(numeric), \(raw: decimalPlaces.description))", as: QueryValue.self)
    }

    public func sign() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("sign(\(self))", as: QueryValue.self)
    }

    public func div(_ divisor: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("div(\(numeric), CAST(\(divisor) AS NUMERIC))", as: QueryValue.self)
    }

    public func mod(_ divisor: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("mod(\(numeric), CAST(\(divisor) AS NUMERIC))", as: QueryValue.self)
    }
}

extension SQL.Query.Expression where QueryValue: BinaryInteger & SQL.Query.Bindable {
    public func div(_ divisor: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("div(\(self), \(divisor))", as: QueryValue.self)
    }

    public func mod(_ divisor: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("mod(\(self), \(divisor))", as: QueryValue.self)
    }

    public func gcd(_ other: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("gcd(\(self), \(other))", as: QueryValue.self)
    }

    public func lcm(_ other: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("lcm(\(self), \(other))", as: QueryValue.self)
    }

    public func factorial() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("factorial(\(self))", as: QueryValue.self)
    }
}

extension SQL.Query.Expression where QueryValue: Numeric & SQL.Query.Bindable {
    public func sqrt() -> some SQL.Query.Expression<Double> {
        SQL.Expression("sqrt(\(self))", as: Double.self)
    }

    public func cbrt() -> some SQL.Query.Expression<Double> {
        SQL.Expression("cbrt(\(self))", as: Double.self)
    }

    public func power(_ exponent: some SQL.Query.Expression<QueryValue>) -> some SQL.Query.Expression<Double> {
        SQL.Expression("power(\(self), \(exponent))", as: Double.self)
    }

    /// The number of decimal digits after the point: as the value is stored, `scale`, or the fewest that represent
    /// it exactly, `min_scale`.
    public func scale(_ kind: PostgreSQL.Scale = .stored) -> some SQL.Query.Expression<Int> {
        switch kind {
        case .stored: SQL.Expression("scale(\(numeric))", as: Int.self)
        case .minimum: SQL.Expression("min_scale(\(numeric))", as: Int.self)
        }
    }

    /// The value without its trailing zeros after the point: `trim_scale`.
    public func trimmed() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("trim_scale(\(numeric))", as: QueryValue.self)
    }

    /// Which of `buckets` equal-width buckets between `low` and `high` the value falls in: `width_bucket`.
    public func bucket(
        from low: some SQL.Query.Expression<QueryValue>,
        to high: some SQL.Query.Expression<QueryValue>,
        of buckets: Cardinal
    ) -> some SQL.Query.Expression<Int> {
        precondition(buckets > .zero, "width_bucket needs at least one bucket, got \(buckets)")
        return SQL.Expression("width_bucket(\(self), \(low), \(high), \(raw: buckets.description))", as: Int.self)
    }

    @available(*, deprecated, message: "rewrite: scale(.minimum)")
    public func minScale() -> some SQL.QueryExpression<Int> {
        scale(.minimum)
    }

    @available(*, deprecated, renamed: "trimmed()")
    public func trimScale() -> some SQL.QueryExpression<QueryValue> {
        trimmed()
    }

    @available(*, deprecated, renamed: "bucket(from:to:of:)")
    public func widthBucket(
        from low: some SQL.QueryExpression<QueryValue>,
        to high: some SQL.QueryExpression<QueryValue>,
        buckets: Cardinal
    ) -> some SQL.QueryExpression<Int> {
        bucket(from: low, to: high, of: buckets)
    }

    fileprivate var numeric: ISO.`9075`.Fragment {
        "CAST(\(self) AS NUMERIC)"
    }
}

extension SQL.Query.Expression where QueryValue == Double {
    public func exp() -> some SQL.Query.Expression<Double> {
        SQL.Expression("exp(\(self))", as: Double.self)
    }

    public func ln() -> some SQL.Query.Expression<Double> {
        SQL.Expression("ln(\(self))", as: Double.self)
    }

    public func log10() -> some SQL.Query.Expression<Double> {
        SQL.Expression("log10(\(self))", as: Double.self)
    }

    public func log(base: some SQL.Query.Expression<Double>) -> some SQL.Query.Expression<Double> {
        SQL.Expression("log(CAST(\(base) AS NUMERIC), \(numeric))", as: Double.self)
    }

    public func erf() -> some SQL.Query.Expression<Double> {
        SQL.Expression("erf(\(self))", as: Double.self)
    }

    public func erfc() -> some SQL.Query.Expression<Double> {
        SQL.Expression("erfc(\(self))", as: Double.self)
    }

    public func degrees() -> some SQL.Query.Expression<Double> {
        SQL.Expression("degrees(\(self))", as: Double.self)
    }

    public func radians() -> some SQL.Query.Expression<Double> {
        SQL.Expression("radians(\(self))", as: Double.self)
    }

    public func sin(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("sin\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func cos(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("cos\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func tan(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("tan\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func cot(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("cot\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func asin(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("asin\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func acos(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("acos\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func atan(_ angle: PostgreSQL.Math.Angle = .radians) -> some SQL.Query.Expression<Double> {
        SQL.Expression("atan\(raw: angle.suffix)(\(self))", as: Double.self)
    }

    public func atan2(
        _ x: some SQL.Query.Expression<Double>,
        _ angle: PostgreSQL.Math.Angle = .radians
    ) -> some SQL.Query.Expression<Double> {
        SQL.Expression("atan2\(raw: angle.suffix)(\(self), \(x))", as: Double.self)
    }

    public func sinh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("sinh(\(self))", as: Double.self)
    }

    public func cosh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("cosh(\(self))", as: Double.self)
    }

    public func tanh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("tanh(\(self))", as: Double.self)
    }

    public func asinh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("asinh(\(self))", as: Double.self)
    }

    public func acosh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("acosh(\(self))", as: Double.self)
    }

    public func atanh() -> some SQL.Query.Expression<Double> {
        SQL.Expression("atanh(\(self))", as: Double.self)
    }
}
