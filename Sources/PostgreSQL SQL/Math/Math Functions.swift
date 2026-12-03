internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: FloatingPoint & SQL.QueryBindable {
    public func ceil() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("ceil(\(self))", as: QueryValue.self)
    }

    public func ceiling() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("ceiling(\(self))", as: QueryValue.self)
    }

    public func floor() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("floor(\(self))", as: QueryValue.self)
    }

    public func trunc() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("trunc(\(self))", as: QueryValue.self)
    }

    public func trunc(decimalPlaces: Int) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("trunc(\(numeric), \(raw: decimalPlaces))", as: QueryValue.self)
    }

    public func sign() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("sign(\(self))", as: QueryValue.self)
    }

    public func div(_ divisor: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("div(\(numeric), CAST(\(divisor) AS NUMERIC))", as: QueryValue.self)
    }

    public func mod(_ divisor: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("mod(\(numeric), CAST(\(divisor) AS NUMERIC))", as: QueryValue.self)
    }
}

extension SQL.QueryExpression where QueryValue: BinaryInteger & SQL.QueryBindable {
    public func div(_ divisor: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("div(\(self), \(divisor))", as: QueryValue.self)
    }

    public func mod(_ divisor: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("mod(\(self), \(divisor))", as: QueryValue.self)
    }

    public func gcd(_ other: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("gcd(\(self), \(other))", as: QueryValue.self)
    }

    public func lcm(_ other: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("lcm(\(self), \(other))", as: QueryValue.self)
    }

    public func factorial() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("factorial(\(self))", as: QueryValue.self)
    }
}

extension SQL.QueryExpression where QueryValue: Numeric & SQL.QueryBindable {
    public func sqrt() -> some SQL.QueryExpression<Double> {
        SQL.Expression("sqrt(\(self))", as: Double.self)
    }

    public func cbrt() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cbrt(\(self))", as: Double.self)
    }

    public func power(_ exponent: some SQL.QueryExpression<QueryValue>) -> some SQL.QueryExpression<Double> {
        SQL.Expression("power(\(self), \(exponent))", as: Double.self)
    }

    public func scale() -> some SQL.QueryExpression<Int> {
        SQL.Expression("scale(\(numeric))", as: Int.self)
    }

    public func minScale() -> some SQL.QueryExpression<Int> {
        SQL.Expression("min_scale(\(numeric))", as: Int.self)
    }

    public func trimScale() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("trim_scale(\(numeric))", as: QueryValue.self)
    }

    public func widthBucket(
        from low: some SQL.QueryExpression<QueryValue>,
        to high: some SQL.QueryExpression<QueryValue>,
        buckets: Int
    ) -> some SQL.QueryExpression<Int> {
        precondition(buckets > 0, "width_bucket needs at least one bucket, got \(buckets)")
        return SQL.Expression("width_bucket(\(self), \(low), \(high), \(raw: buckets))", as: Int.self)
    }

    fileprivate var numeric: ISO.`9075`.Fragment {
        "CAST(\(self) AS NUMERIC)"
    }
}

extension SQL.QueryExpression where QueryValue == Double {
    public func exp() -> some SQL.QueryExpression<Double> {
        SQL.Expression("exp(\(self))", as: Double.self)
    }

    public func ln() -> some SQL.QueryExpression<Double> {
        SQL.Expression("ln(\(self))", as: Double.self)
    }

    public func log10() -> some SQL.QueryExpression<Double> {
        SQL.Expression("log10(\(self))", as: Double.self)
    }

    public func log(base: some SQL.QueryExpression<Double>) -> some SQL.QueryExpression<Double> {
        SQL.Expression("log(CAST(\(base) AS NUMERIC), \(numeric))", as: Double.self)
    }

    public func erf() -> some SQL.QueryExpression<Double> {
        SQL.Expression("erf(\(self))", as: Double.self)
    }

    public func erfc() -> some SQL.QueryExpression<Double> {
        SQL.Expression("erfc(\(self))", as: Double.self)
    }

    public func degrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("degrees(\(self))", as: Double.self)
    }

    public func radians() -> some SQL.QueryExpression<Double> {
        SQL.Expression("radians(\(self))", as: Double.self)
    }

    public func sin() -> some SQL.QueryExpression<Double> {
        SQL.Expression("sin(\(self))", as: Double.self)
    }

    public func cos() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cos(\(self))", as: Double.self)
    }

    public func tan() -> some SQL.QueryExpression<Double> {
        SQL.Expression("tan(\(self))", as: Double.self)
    }

    public func cot() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cot(\(self))", as: Double.self)
    }

    public func asin() -> some SQL.QueryExpression<Double> {
        SQL.Expression("asin(\(self))", as: Double.self)
    }

    public func acos() -> some SQL.QueryExpression<Double> {
        SQL.Expression("acos(\(self))", as: Double.self)
    }

    public func atan() -> some SQL.QueryExpression<Double> {
        SQL.Expression("atan(\(self))", as: Double.self)
    }

    public func atan2(_ x: some SQL.QueryExpression<Double>) -> some SQL.QueryExpression<Double> {
        SQL.Expression("atan2(\(self), \(x))", as: Double.self)
    }

    public func sinDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("sind(\(self))", as: Double.self)
    }

    public func cosDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cosd(\(self))", as: Double.self)
    }

    public func tanDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("tand(\(self))", as: Double.self)
    }

    public func cotDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cotd(\(self))", as: Double.self)
    }

    public func asinDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("asind(\(self))", as: Double.self)
    }

    public func acosDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("acosd(\(self))", as: Double.self)
    }

    public func atanDegrees() -> some SQL.QueryExpression<Double> {
        SQL.Expression("atand(\(self))", as: Double.self)
    }

    public func atan2Degrees(_ x: some SQL.QueryExpression<Double>) -> some SQL.QueryExpression<Double> {
        SQL.Expression("atan2d(\(self), \(x))", as: Double.self)
    }

    public func sinh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("sinh(\(self))", as: Double.self)
    }

    public func cosh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("cosh(\(self))", as: Double.self)
    }

    public func tanh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("tanh(\(self))", as: Double.self)
    }

    public func asinh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("asinh(\(self))", as: Double.self)
    }

    public func acosh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("acosh(\(self))", as: Double.self)
    }

    public func atanh() -> some SQL.QueryExpression<Double> {
        SQL.Expression("atanh(\(self))", as: Double.self)
    }
}
