internal import Cardinal
internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    public func initcap() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("initcap(\(self))", as: QueryValue.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's quote_nullable.
    public func quoteNullable() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_nullable(\(self))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue == String {
    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's char_length.
    public func charLength() -> some SQL.QueryExpression<Int> {
        SQL.Expression("char_length(\(self))", as: Int.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's bit_length.
    public func bitLength() -> some SQL.QueryExpression<Int> {
        SQL.Expression("bit_length(\(self))", as: Int.self)
    }

    public func lpad(to length: Cardinal, with fill: String = " ") -> some SQL.QueryExpression<String> {
        SQL.Expression("lpad(\(self), \(raw: length.description), \(bind: fill))", as: String.self)
    }

    public func rpad(to length: Cardinal, with fill: String = " ") -> some SQL.QueryExpression<String> {
        SQL.Expression("rpad(\(self), \(raw: length.description), \(bind: fill))", as: String.self)
    }

    public func left(_ count: Cardinal) -> some SQL.QueryExpression<String> {
        SQL.Expression("left(\(self), \(raw: count.description))", as: String.self)
    }

    public func right(_ count: Cardinal) -> some SQL.QueryExpression<String> {
        SQL.Expression("right(\(self), \(raw: count.description))", as: String.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's split_part.
    public func splitPart(delimiter: String, field: Cardinal) -> some SQL.QueryExpression<String> {
        SQL.Expression("split_part(\(self), \(bind: delimiter), \(raw: field.description))", as: String.self)
    }

    public func position(of substring: some SQL.QueryExpression<String>) -> some SQL.QueryExpression<Int> {
        SQL.Expression("position(\(substring) IN \(self))", as: Int.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's starts_with.
    public func startsWith(_ prefix: some SQL.QueryExpression<String>) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("starts_with(\(self), \(prefix))", as: Bool.self)
    }

    public func translate(from: String, to: String) -> some SQL.QueryExpression<String> {
        SQL.Expression("translate(\(self), \(bind: from), \(bind: to))", as: String.self)
    }

    public func overlay(
        placing replacement: some SQL.QueryExpression<String>,
        from position: Cardinal,
        for length: Cardinal? = nil
    ) -> some SQL.QueryExpression<String> {
        let count: ISO.`9075`.Fragment = length.map { " FOR \(raw: $0.description)" } ?? ""
        return SQL.Expression(
            "overlay(\(self) PLACING \(replacement) FROM \(raw: position.description)\(count))",
            as: String.self
        )
    }

    @_disfavoredOverload
    public func reversed() -> some SQL.QueryExpression<String> {
        SQL.Expression("reverse(\(self))", as: String.self)
    }

    public func repeated(_ times: Cardinal) -> some SQL.QueryExpression<String> {
        SQL.Expression("repeat(\(self), \(raw: times.description))", as: String.self)
    }

    public func md5() -> some SQL.QueryExpression<String> {
        SQL.Expression("md5(\(self))", as: String.self)
    }

    public func ascii() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("ascii(\(self))", as: Int?.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's quote_literal.
    public func quoteLiteral() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_literal(\(self))", as: String.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's quote_ident.
    public func quoteIdent() -> some SQL.QueryExpression<String> {
        SQL.Expression("quote_ident(\(self))", as: String.self)
    }
}

extension SQL.QueryExpression where QueryValue: _OptionalPromotable<String?> {
    /// The text split at each separator, with the parts equal to `null` read as NULL: `string_to_array`.
    public func split(separator: String, null: String? = nil) -> some SQL.QueryExpression<PostgreSQL.Array<String?>?> {
        let null: ISO.`9075`.Fragment = null.map { ", \(bind: $0)" } ?? ""
        return SQL.Expression(
            "string_to_array(\(self), \(bind: separator)\(null))",
            as: PostgreSQL.Array<String?>?.self
        )
    }
}

extension SQL.QueryExpression where QueryValue == String? {
    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's char_length.
    public func charLength() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("char_length(\(self))", as: Int?.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's bit_length.
    public func bitLength() -> some SQL.QueryExpression<Int?> {
        SQL.Expression("bit_length(\(self))", as: Int?.self)
    }
}
