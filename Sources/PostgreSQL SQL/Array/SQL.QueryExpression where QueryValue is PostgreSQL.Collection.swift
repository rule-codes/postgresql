public import Cardinal
public import Difference
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: PostgreSQL.Collection {
    public func contains<Other: SQL.Query.Expression>(_ other: Other) -> some SQL.Query.Expression<Bool>
    where Other.QueryValue: PostgreSQL.Collection, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) @> \(other))", as: Bool.self)
    }

    public func isContained<Other: SQL.Query.Expression>(by other: Other) -> some SQL.Query.Expression<Bool>
    where Other.QueryValue: PostgreSQL.Collection, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) <@ \(other))", as: Bool.self)
    }

    public func overlaps<Other: SQL.Query.Expression>(_ other: Other) -> some SQL.Query.Expression<Bool>
    where Other.QueryValue: PostgreSQL.Collection, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) && \(other))", as: Bool.self)
    }

    public func concatenated<Other: SQL.Query.Expression>(with other: Other) -> some SQL.Query.Expression<QueryValue>
    where Other.QueryValue: PostgreSQL.Collection, Other.QueryValue.Element == QueryValue.Element {
        SQL.Expression("(\(self) || \(other))", as: QueryValue.self)
    }

    public func appending(_ element: some SQL.Query.Expression<QueryValue.Element>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("array_append(\(self), \(element))", as: QueryValue.self)
    }

    public func prepending(_ element: some SQL.Query.Expression<QueryValue.Element>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("array_prepend(\(element), \(self))", as: QueryValue.self)
    }

    public func removing(_ element: some SQL.Query.Expression<QueryValue.Element>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("array_remove(\(self), \(element))", as: QueryValue.self)
    }

    public func replacing(
        _ element: some SQL.Query.Expression<QueryValue.Element>,
        with replacement: some SQL.Query.Expression<QueryValue.Element>
    ) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("array_replace(\(self), \(element), \(replacement))", as: QueryValue.self)
    }

    public func position(
        of element: some SQL.Query.Expression<QueryValue.Element>,
        from start: Cardinal? = nil
    ) -> some SQL.Query.Expression<Int?> {
        let start: ISO.`9075`.Fragment = start.map { ", \(raw: $0.description)" } ?? ""
        return SQL.Expression("array_position(\(self), \(element)\(start))", as: Int?.self)
    }

    public func positions(
        of element: some SQL.Query.Expression<QueryValue.Element>
    ) -> some SQL.Query.Expression<PostgreSQL.Array<Int>?> {
        SQL.Expression("array_positions(\(self), \(element))", as: PostgreSQL.Array<Int>?.self)
    }

    public func element(at index: Difference) -> some SQL.Query.Expression<QueryValue.Element._Optionalized> {
        SQL.Expression("(\(self))[\(raw: index.description)]", as: QueryValue.Element._Optionalized.self)
    }

    public func slice(_ indices: ClosedRange<Int>) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self))[\(raw: indices.lowerBound):\(raw: indices.upperBound)]", as: QueryValue.self)
    }

    public func cardinality() -> some SQL.Query.Expression<Int?> {
        SQL.Expression("cardinality(\(self))", as: Int?.self)
    }

    public func length(dimension: Cardinal = 1) -> some SQL.Query.Expression<Int?> {
        SQL.Expression("array_length(\(self), \(raw: dimension.description))", as: Int?.self)
    }

    public func lower(dimension: Cardinal = 1) -> some SQL.Query.Expression<Int?> {
        SQL.Expression("array_lower(\(self), \(raw: dimension.description))", as: Int?.self)
    }

    public func upper(dimension: Cardinal = 1) -> some SQL.Query.Expression<Int?> {
        SQL.Expression("array_upper(\(self), \(raw: dimension.description))", as: Int?.self)
    }

    /// The number of the array's dimensions: PostgreSQL's `array_ndims`.
    public func rank() -> some SQL.Query.Expression<Int?> {
        SQL.Expression("array_ndims(\(self))", as: Int?.self)
    }

    public func dimensions() -> some SQL.Query.Expression<String?> {
        SQL.Expression("array_dims(\(self))", as: String?.self)
    }

    /// The elements as text between separators: PostgreSQL's `array_to_string`.
    public func joined(separator: String, null: String? = nil) -> some SQL.Query.Expression<String?> {
        let null: ISO.`9075`.Fragment = null.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression("array_to_string(\(self), \(bind: separator)\(null))", as: String?.self)
    }
}
