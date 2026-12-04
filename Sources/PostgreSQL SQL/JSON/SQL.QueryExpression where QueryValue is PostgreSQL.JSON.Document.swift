public import Byte
public import Difference
internal import ISO_9075_Foundation
public import SQL

extension SQL.QueryExpression where QueryValue: PostgreSQL.JSON.Document {
    public func setting(
        _ path: [String],
        to value: some Codable,
        ifMissing missing: PostgreSQL.JSON.Missing = .create
    ) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression(
            "jsonb_set(\(self), \(PostgreSQL.JSON.textArray(path)), \(PostgreSQL.JSON.document(value)), \(bind: missing == .create))",
            as: QueryValue.self
        )
    }

    public func inserting(
        _ value: some Codable,
        at path: [String],
        placement: PostgreSQL.JSON.Placement = .before
    ) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression(
            "jsonb_insert(\(self), \(PostgreSQL.JSON.textArray(path)), \(PostgreSQL.JSON.document(value)), \(bind: placement == .after))",
            as: QueryValue.self
        )
    }

    public func strippingNulls() -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("jsonb_strip_nulls(\(self))", as: QueryValue.self)
    }

    public func pretty() -> some SQL.QueryExpression<String> {
        SQL.Expression("jsonb_pretty(\(self))", as: String.self)
    }

    public func type() -> some SQL.QueryExpression<String> {
        SQL.Expression("jsonb_typeof(\(self))", as: String.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's jsonb_array_length; length() is SQL's text length.
    public func arrayLength() -> some SQL.QueryExpression<Int> {
        SQL.Expression("jsonb_array_length(\(self))", as: Int.self)
    }

    public func extractPath(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]?> {
        SQL.Expression(
            "\(raw: format.rawValue)_extract_path(\(self), VARIADIC \(PostgreSQL.JSON.textArray(path)))",
            as: [Byte]?.self
        )
    }

    public func extractPathText(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String?> {
        SQL.Expression(
            "\(raw: format.rawValue)_extract_path_text(\(self), VARIADIC \(PostgreSQL.JSON.textArray(path)))",
            as: String?.self
        )
    }

    public func pathExists(_ path: String) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("jsonb_path_exists(\(self), \(bind: path)::jsonpath)", as: Bool.self)
    }

    public func pathQuery(_ path: String) -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression("jsonb_path_query(\(self), \(bind: path)::jsonpath)", as: [Byte].self)
    }

    public func arrayElements(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression("\(raw: format.rawValue)_array_elements(\(self))", as: [Byte].self)
    }

    public func arrayElementsText(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String> {
        SQL.Expression("\(raw: format.rawValue)_array_elements_text(\(self))", as: String.self)
    }

    public func each(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<(String, [Byte])> {
        SQL.Expression("\(raw: format.rawValue)_each(\(self))", as: (String, [Byte]).self)
    }

    public func eachText(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<(String, String)> {
        SQL.Expression("\(raw: format.rawValue)_each_text(\(self))", as: (String, String).self)
    }

    public func objectKeys(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String> {
        SQL.Expression("\(raw: format.rawValue)_object_keys(\(self))", as: String.self)
    }

    public func field(_ key: String) -> some SQL.QueryExpression<[Byte]?> {
        SQL.Expression("(\(self) -> \(bind: key))", as: [Byte]?.self)
    }

    public func field(_ key: String, as _: String.Type) -> some SQL.QueryExpression<String?> {
        SQL.Expression("(\(self) ->> \(bind: key))", as: String?.self)
    }

    public func element(at index: Difference) -> some SQL.QueryExpression<[Byte]?> {
        SQL.Expression("(\(self) -> \(raw: index.description))", as: [Byte]?.self)
    }

    public func element(at index: Difference, as _: String.Type) -> some SQL.QueryExpression<String?> {
        SQL.Expression("(\(self) ->> \(raw: index.description))", as: String?.self)
    }

    public func value(at path: [String]) -> some SQL.QueryExpression<[Byte]?> {
        SQL.Expression("(\(self) #> \(PostgreSQL.JSON.textArray(path)))", as: [Byte]?.self)
    }

    public func value(at path: [String], as _: String.Type) -> some SQL.QueryExpression<String?> {
        SQL.Expression("(\(self) #>> \(PostgreSQL.JSON.textArray(path)))", as: String?.self)
    }

    public func contains(_ value: some Codable) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) @> \(PostgreSQL.JSON.document(value)))", as: Bool.self)
    }

    public func isContained(by value: some Codable) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) <@ \(PostgreSQL.JSON.document(value)))", as: Bool.self)
    }

    public func hasKey(_ key: String) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) ? \(bind: key))", as: Bool.self)
    }

    public func hasAny(of keys: [String]) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) ?| \(PostgreSQL.JSON.textArray(keys)))", as: Bool.self)
    }

    public func hasAll(of keys: [String]) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) ?& \(PostgreSQL.JSON.textArray(keys)))", as: Bool.self)
    }

    public func concat(_ value: some Codable) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) || \(PostgreSQL.JSON.document(value)))", as: QueryValue.self)
    }

    public func removing(_ key: String) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) - \(bind: key))", as: QueryValue.self)
    }

    public func removing(keys: [String]) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) - \(PostgreSQL.JSON.textArray(keys)))", as: QueryValue.self)
    }

    public func removing(at index: Difference) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) - \(raw: index.description))", as: QueryValue.self)
    }

    public func removing(path: [String]) -> some SQL.QueryExpression<QueryValue> {
        SQL.Expression("(\(self) #- \(PostgreSQL.JSON.textArray(path)))", as: QueryValue.self)
    }

    public func exists(path: String) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) @? \(bind: path)::jsonpath)", as: Bool.self)
    }

    public func matches(path: String) -> some SQL.QueryExpression<Bool> {
        SQL.Expression("(\(self) @@ \(bind: path)::jsonpath)", as: Bool.self)
    }
}
