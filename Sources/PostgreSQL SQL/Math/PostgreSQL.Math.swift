internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Math {}
}

extension PostgreSQL.Math {
    public static func pi() -> some SQL.Query.Expression<Double> {
        SQL.Expression("pi()", as: Double.self)
    }

    public static func random() -> some SQL.Query.Expression<Double> {
        SQL.Expression("random()", as: Double.self)
    }

    public static func random(in range: ClosedRange<Int>) -> some SQL.Query.Expression<Int> {
        SQL.Expression("random(\(bind: range.lowerBound), \(bind: range.upperBound))", as: Int.self)
    }

    public static func random(in range: ClosedRange<Double>) -> some SQL.Query.Expression<Double> {
        SQL.Expression(
            "random(CAST(\(bind: range.lowerBound) AS NUMERIC), CAST(\(bind: range.upperBound) AS NUMERIC))",
            as: Double.self
        )
    }

    /// A random value from the normal distribution with `mean` and `deviation`: `random_normal`.
    public static func random(mean: Double, deviation: Double) -> some SQL.Query.Expression<Double> {
        SQL.Expression("random_normal(\(bind: mean), \(bind: deviation))", as: Double.self)
    }

    @available(*, deprecated, renamed: "random(mean:deviation:)")
    public static func randomNormal(mean: Double = 0, standardDeviation: Double = 1) -> some SQL.QueryExpression<Double> {
        random(mean: mean, deviation: standardDeviation)
    }

    public static func setseed(_ seed: some SQL.Query.Expression<Double>) -> some SQL.Query.Expression<Void> {
        SQL.Expression("setseed(\(seed))", as: Void.self)
    }
}
