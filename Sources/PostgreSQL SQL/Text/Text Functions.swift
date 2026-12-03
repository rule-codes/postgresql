internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func initcap() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("initcap(\(self))", as: QueryValue.self)
    }

    public func quoteNullable() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_nullable(\(self))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue == String {
    public func charLength() -> some SQL.QueryExpression<Int> {
        SQL.Expression("char_length(\(self))", as: Int.self)
    }

    public func bitLength() -> some SQL.QueryExpression<Int> {
        SQL.Expression("bit_length(\(self))", as: Int.self)
    }

    public func lpad(to length: Int, with fill: String = " ") -> some SQL.QueryExpression<String> {
        SQL.Expression("lpad(\(self), \(raw: length), \(bind: fill))", as: String.self)
    }

    public func rpad(to length: Int, with fill: String = " ") -> some SQL.QueryExpression<String> {
        SQL.Expression("rpad(\(self), \(raw: length), \(bind: fill))", as: String.self)
    }

    public func left(_ count: Int) -> some SQL.QueryExpression<String> {
        SQL.Expression("left(\(self), \(raw: count))", as: String.self)
    }

    public func right(_ count: Int) -> some SQL.QueryExpression<String> {
        SQL.Expression("right(\(self), \(raw: count))", as: String.self)
    }

    public func splitPart(delimiter: String, field: Int) -> some SQL.QueryExpression<String> {
        SQL.Expression("split_part(\(self), \(bind: delimiter), \(raw: field))", as: String.self)
    }

    public func position(of substring: some SQL.QueryExpression<String>) -> some SQL.QueryExpression<Int> {
        SQL.Expression("position(\(substring) IN \(self))", as: Int.self)
    }

    public func startsWith(_ prefix: some SQL.QueryExpression<String>) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("starts_with(\(self), \(prefix))", as: Bool.self)
    }

    public func translate(from: String, to: String) -> some SQL.QueryExpression<String> {
        SQL.Expression("translate(\(self), \(bind: from), \(bind: to))", as: String.self)
    }

    public func overlay(
        placing replacement: some SQL.QueryExpression<String>,
        from position: Int,
        for length: Int? = nil
    ) -> some SQL.QueryExpression<String> {
        let count: ISO.`9075`.Fragment = length.map { " FOR \(raw: $0)" } ?? ""
        return SQL.Expression(
            "overlay(\(self) PLACING \(replacement) FROM \(raw: position)\(count))",
            as: String.self
        )
    }

    @_disfavoredOverload
    public func reversed() -> some SQL.QueryExpression<String> {
        SQL.Expression("reverse(\(self))", as: String.self)
    }

    public func repeated(_ times: Int) -> some SQL.QueryExpression<String> {
        SQL.Expression("repeat(\(self), \(raw: times))", as: String.self)
    }

    public func md5() -> some SQL.QueryExpression<String> {
        SQL.Expression("md5(\(self))", as: String.self)
    }

    public func ascii() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("ascii(\(self))", as: Int?.self)
    }

    public func quoteLiteral() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_literal(\(self))", as: String.self)
    }

    public func quoteIdent() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_ident(\(self))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue == String? {
    public func charLength() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("char_length(\(self))", as: Int?.self)
    }

    public func bitLength() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("bit_length(\(self))", as: Int?.self)
    }
}
