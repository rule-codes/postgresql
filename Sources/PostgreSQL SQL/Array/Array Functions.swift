internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: PostgreSQL.ArrayRepresentable {
    public func contains<Other: SQL.QueryExpression>(_ other: Other) -> some SQL.QueryExpression<Bool>
    where Other.QueryValue: PostgreSQL.ArrayRepresentable, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) @> \(other))", as: Bool.self)
    }

    public func isContained<Other: SQL.QueryExpression>(by other: Other) -> some SQL.QueryExpression<Bool>
    where Other.QueryValue: PostgreSQL.ArrayRepresentable, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) <@ \(other))", as: Bool.self)
    }

    public func overlaps<Other: SQL.QueryExpression>(_ other: Other) -> some SQL.QueryExpression<Bool>
    where Other.QueryValue: PostgreSQL.ArrayRepresentable, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) && \(other))", as: Bool.self)
    }

    public func concatenated<Other: SQL.QueryExpression>(with other: Other) -> some SQL.QueryExpression<QueryValue>
    where Other.QueryValue: PostgreSQL.ArrayRepresentable, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) || \(other))", as: QueryValue.self)
    }

    public func appending(_ element: some SQL.QueryExpression<QueryValue.Element>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("array_append(\(self), \(element))", as: QueryValue.self)
    }

    public func prepending(_ element: some SQL.QueryExpression<QueryValue.Element>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("array_prepend(\(element), \(self))", as: QueryValue.self)
    }

    public func removing(_ element: some SQL.QueryExpression<QueryValue.Element>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("array_remove(\(self), \(element))", as: QueryValue.self)
    }

    public func replacing(
        _ element: some SQL.QueryExpression<QueryValue.Element>,
        with replacement: some SQL.QueryExpression<QueryValue.Element>
    ) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("array_replace(\(self), \(element), \(replacement))", as: QueryValue.self)
    }

    public func position(
        of element: some SQL.QueryExpression<QueryValue.Element>,
        from start: Int? = nil
    ) -> some SQL.QueryExpression<Int?> {
        let start: ISO.`9075`.Fragment = start.map { ", \(raw: $0)" } ?? ""
        return SQL.Expression("array_position(\(self), \(element)\(start))", as: Int?.self)
    }

    public func positions(
        of element: some SQL.QueryExpression<QueryValue.Element>
    ) -> some SQL.QueryExpression<PostgreSQL.Array<Int>?> {
        SQL.Expression("array_positions(\(self), \(element))", as: PostgreSQL.Array<Int>?.self)
    }

    public func element(at index: Int) -> some SQL.QueryExpression<QueryValue.Element._Optionalized> {
        SQL.Expression("(\(self))[\(raw: index)]", as: QueryValue.Element._Optionalized.self)
    }

    public func slice(_ indices: ClosedRange<Int>) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self))[\(raw: indices.lowerBound):\(raw: indices.upperBound)]", as: QueryValue.self)
    }

    public func cardinality() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("cardinality(\(self))", as: Int?.self)
    }

    public func length(dimension: Int = 1) -> some SQL.QueryExpression<Int?> {
        SQL.Expression("array_length(\(self), \(raw: dimension))", as: Int?.self)
    }

    public func lowerBound(dimension: Int = 1) -> some SQL.QueryExpression<Int?> {
        SQL.Expression("array_lower(\(self), \(raw: dimension))", as: Int?.self)
    }

    public func upperBound(dimension: Int = 1) -> some SQL.QueryExpression<Int?> {
        SQL.Expression("array_upper(\(self), \(raw: dimension))", as: Int?.self)
    }

    public func dimensionCount() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("array_ndims(\(self))", as: Int?.self)
    }

    public func dimensions() -> some SQL.QueryExpression<String?> {
        SQL.Expression("array_dims(\(self))", as: String?.self)
    }

    public func arrayToString(separator: String, null: String? = nil) -> some SQL.QueryExpression<String?> {
        let null: ISO.`9075`.Fragment = null.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression("array_to_string(\(self), \(bind: separator)\(null))", as: String?.self)
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func stringToArray(separator: String, null: String? = nil) -> some SQL.QueryExpression<PostgreSQL.Array<String?>?> {
        let null: ISO.`9075`.Fragment = null.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression(
            "string_to_array(\(self), \(bind: separator)\(null))",
            as: PostgreSQL.Array<String?>?.self
        )
    }
}

extension PostgreSQL.Array {
    public static func fill(_ value: some SQL.QueryExpression<Element>, count: Int) -> some SQL.QueryExpression<Self> {
        precondition(count >= 0, "array_fill needs a non-negative length, got \(count)")
        return SQL.Expression("array_fill(\(value), ARRAY[\(raw: count)])", as: Self.self)
    }
}
