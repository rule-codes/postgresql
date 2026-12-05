public import Byte
public import Difference
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue: PostgreSQL.JSON.Document {
    public func setting(
        _ path: [String],
        to value: some Codable,
        ifMissing missing: PostgreSQL.JSON.Missing = .create
    ) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression(
            "jsonb_set(\(self), \(PostgreSQL.JSON.textArray(path)), \(PostgreSQL.JSON.document(value)), \(bind: missing == .create))",
            as: QueryValue.self
        )
    }

    public func inserting(
        _ value: some Codable,
        at path: [String],
        placement: PostgreSQL.JSON.Placement = .before
    ) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression(
            "jsonb_insert(\(self), \(PostgreSQL.JSON.textArray(path)), \(PostgreSQL.JSON.document(value)), \(bind: placement == .after))",
            as: QueryValue.self
        )
    }

    /// The document without its fields whose value is null: `jsonb_strip_nulls`.
    public func pruned() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("jsonb_strip_nulls(\(self))", as: QueryValue.self)
    }

    @available(*, deprecated, renamed: "pruned()")
    public func compacted() -> some SQL.Query.Expression<QueryValue> {
        pruned()
    }

    @available(*, deprecated, renamed: "pruned()")
    public func strippingNulls() -> some SQL.QueryExpression<QueryValue> {
        pruned()
    }

    public func pretty() -> some SQL.Query.Expression<String> {
        SQL.Expression("jsonb_pretty(\(self))", as: String.self)
    }

    public func type() -> some SQL.Query.Expression<String> {
        SQL.Expression("jsonb_typeof(\(self))", as: String.self)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's jsonb_array_length; length() is SQL's text length.
    public func arrayLength() -> some SQL.Query.Expression<Int> {
        SQL.Expression("jsonb_array_length(\(self))", as: Int.self)
    }

    /// The value at `path`: `jsonb_extract_path`, `json_extract_path`.
    public func extract(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<[Byte]?> {
        SQL.Expression(
            "\(raw: format.rawValue)_extract_path(\(self), VARIADIC \(PostgreSQL.JSON.textArray(path)))",
            as: [Byte]?.self
        )
    }

    /// The value at `path` as text: `jsonb_extract_path_text`, `json_extract_path_text`.
    public func extract(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb,
        as _: String.Type
    ) -> some SQL.Query.Expression<String?> {
        SQL.Expression(
            "\(raw: format.rawValue)_extract_path_text(\(self), VARIADIC \(PostgreSQL.JSON.textArray(path)))",
            as: String?.self
        )
    }

    /// Whether the JSON path `path` finds an item in the document: `jsonb_path_exists`.
    public func contains(path: String) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("jsonb_path_exists(\(self), \(bind: path)::jsonpath)", as: Bool.self)
    }

    /// The items that the JSON path `path` finds in the document: `jsonb_path_query`.
    public func query(path: String) -> some SQL.Query.Expression<[Byte]> {
        SQL.Expression("jsonb_path_query(\(self), \(bind: path)::jsonpath)", as: [Byte].self)
    }

    /// The elements of the JSON array, one row each: `jsonb_array_elements`, `json_array_elements`.
    public func elements(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<[Byte]> {
        SQL.Expression("\(raw: format.rawValue)_array_elements(\(self))", as: [Byte].self)
    }

    /// The elements of the JSON array as text, one row each: `jsonb_array_elements_text`,
    /// `json_array_elements_text`.
    public func elements(
        format: PostgreSQL.JSON.Format = .jsonb,
        as _: String.Type
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression("\(raw: format.rawValue)_array_elements_text(\(self))", as: String.self)
    }

    @available(*, deprecated, renamed: "extract(_:format:)")
    public func extractPath(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]?> {
        extract(path, format: format)
    }

    @available(*, deprecated, message: "rewrite: extract($0, format: $1, as: String.self)")
    public func extractPathText(
        _ path: [String],
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String?> {
        extract(path, format: format, as: String.self)
    }

    @available(*, deprecated, renamed: "contains(path:)")
    public func pathExists(_ path: String) -> some SQL.QueryExpression<Bool> {
        contains(path: path)
    }

    @available(*, deprecated, renamed: "query(path:)")
    public func pathQuery(_ path: String) -> some SQL.QueryExpression<[Byte]> {
        query(path: path)
    }

    @available(*, deprecated, renamed: "elements(format:)")
    public func arrayElements(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        elements(format: format)
    }

    @available(*, deprecated, message: "rewrite: elements(format: $0, as: String.self)")
    public func arrayElementsText(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String> {
        elements(format: format, as: String.self)
    }

    public func each(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<(String, [Byte])> {
        SQL.Expression("\(raw: format.rawValue)_each(\(self))", as: (String, [Byte]).self)
    }

    /// The fields of the JSON object as key and text, one row each: `jsonb_each_text`, `json_each_text`.
    public func each(
        format: PostgreSQL.JSON.Format = .jsonb,
        as _: String.Type
    ) -> some SQL.Query.Expression<(String, String)> {
        SQL.Expression("\(raw: format.rawValue)_each_text(\(self))", as: (String, String).self)
    }

    /// The keys of the JSON object, one row each: `jsonb_object_keys`, `json_object_keys`.
    public func keys(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression("\(raw: format.rawValue)_object_keys(\(self))", as: String.self)
    }

    @available(*, deprecated, message: "rewrite: each(format: $0, as: String.self)")
    public func eachText(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<(String, String)> {
        each(format: format, as: String.self)
    }

    @available(*, deprecated, renamed: "keys(format:)")
    public func objectKeys(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.QueryExpression<String> {
        keys(format: format)
    }

    public func field(_ key: String) -> some SQL.Query.Expression<[Byte]?> {
        SQL.Expression("(\(self) -> \(bind: key))", as: [Byte]?.self)
    }

    public func field(_ key: String, as _: String.Type) -> some SQL.Query.Expression<String?> {
        SQL.Expression("(\(self) ->> \(bind: key))", as: String?.self)
    }

    public func element(at index: Difference) -> some SQL.Query.Expression<[Byte]?> {
        SQL.Expression("(\(self) -> \(raw: index.description))", as: [Byte]?.self)
    }

    public func element(at index: Difference, as _: String.Type) -> some SQL.Query.Expression<String?> {
        SQL.Expression("(\(self) ->> \(raw: index.description))", as: String?.self)
    }

    public func value(at path: [String]) -> some SQL.Query.Expression<[Byte]?> {
        SQL.Expression("(\(self) #> \(PostgreSQL.JSON.textArray(path)))", as: [Byte]?.self)
    }

    public func value(at path: [String], as _: String.Type) -> some SQL.Query.Expression<String?> {
        SQL.Expression("(\(self) #>> \(PostgreSQL.JSON.textArray(path)))", as: String?.self)
    }

    public func contains(_ value: some Codable) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) @> \(PostgreSQL.JSON.document(value)))", as: Bool.self)
    }

    public func isContained(by value: some Codable) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) <@ \(PostgreSQL.JSON.document(value)))", as: Bool.self)
    }

    public func hasKey(_ key: String) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) ? \(bind: key))", as: Bool.self)
    }

    public func hasAny(of keys: [String]) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) ?| \(PostgreSQL.JSON.textArray(keys)))", as: Bool.self)
    }

    public func hasAll(of keys: [String]) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) ?& \(PostgreSQL.JSON.textArray(keys)))", as: Bool.self)
    }

    public func concat(_ value: some Codable) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) || \(PostgreSQL.JSON.document(value)))", as: QueryValue.self)
    }

    public func removing(_ key: String) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) - \(bind: key))", as: QueryValue.self)
    }

    public func removing(keys: [String]) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) - \(PostgreSQL.JSON.textArray(keys)))", as: QueryValue.self)
    }

    public func removing(at index: Difference) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) - \(raw: index.description))", as: QueryValue.self)
    }

    public func removing(path: [String]) -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("(\(self) #- \(PostgreSQL.JSON.textArray(path)))", as: QueryValue.self)
    }

    public func exists(path: String) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) @? \(bind: path)::jsonpath)", as: Bool.self)
    }

    public func matches(path: String) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("(\(self) @@ \(bind: path)::jsonpath)", as: Bool.self)
    }
}
