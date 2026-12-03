internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public enum Math {}
}

extension PostgreSQL.Math {
    public static func pi() -> some SQL.QueryExpression<Double> {
        SQL.Expression("pi()", as: Double.self)
    }

    public static func random() -> some SQL.QueryExpression<Double> {
        SQL.Expression("random()", as: Double.self)
    }

    public static func random(in range: ClosedRange<Int>) -> some SQL.QueryExpression<Int> {
        SQL.Expression("random(\(bind: range.lowerBound), \(bind: range.upperBound))", as: Int.self)
    }

    public static func random(in range: ClosedRange<Double>) -> some SQL.QueryExpression<Double> {
        SQL.Expression(
            "random(CAST(\(bind: range.lowerBound) AS NUMERIC), CAST(\(bind: range.upperBound) AS NUMERIC))",
            as: Double.self
        )
    }

    public static func randomNormal(mean: Double = 0, standardDeviation: Double = 1) -> some SQL.QueryExpression<Double> {
        SQL.Expression("random_normal(\(bind: mean), \(bind: standardDeviation))", as: Double.self)
    }

    public static func setseed(_ seed: some SQL.QueryExpression<Double>) -> some SQL.QueryExpression<Void> {
        SQL.Expression("setseed(\(seed))", as: Void.self)
    }
}
