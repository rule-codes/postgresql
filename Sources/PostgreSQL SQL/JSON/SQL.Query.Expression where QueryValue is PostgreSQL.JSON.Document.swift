public import Difference
internal import ISO_9075_2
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

    public func pruned() -> some SQL.Query.Expression<QueryValue> {
        SQL.Expression("jsonb_strip_nulls(\(self))", as: QueryValue.self)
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

    public func extract(_ path: [String]) -> some SQL.Query.Expression<PostgreSQL.JSON.Text?> {
        value(at: path)
    }

    public func extract(_ path: [String], as _: String.Type) -> some SQL.Query.Expression<String?> {
        value(at: path, as: String.self)
    }

    public func contains(path: String) -> some SQL.Query.Expression<Bool> {
        SQL.Expression("jsonb_path_exists(\(self), \(bind: path)::jsonpath)", as: Bool.self)
    }

    public func query(path: String) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression("jsonb_path_query(\(self), \(bind: path)::jsonpath)", as: PostgreSQL.JSON.Text.self)
    }

    public func elements(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression("\(raw: format.rawValue)_array_elements(\(self))", as: PostgreSQL.JSON.Text.self)
    }

    public func elements(
        format: PostgreSQL.JSON.Format = .jsonb,
        as _: String.Type
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression("\(raw: format.rawValue)_array_elements_text(\(self))", as: String.self)
    }

    public func each(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<(String, PostgreSQL.JSON.Text)> {
        SQL.Expression("\(raw: format.rawValue)_each(\(self))", as: (String, PostgreSQL.JSON.Text).self)
    }

    public func each(
        format: PostgreSQL.JSON.Format = .jsonb,
        as _: String.Type
    ) -> some SQL.Query.Expression<(String, String)> {
        SQL.Expression("\(raw: format.rawValue)_each_text(\(self))", as: (String, String).self)
    }

    public func keys(
        format: PostgreSQL.JSON.Format = .jsonb
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression("\(raw: format.rawValue)_object_keys(\(self))", as: String.self)
    }

    public func field(_ key: String) -> some SQL.Query.Expression<PostgreSQL.JSON.Text?> {
        SQL.Expression("(\(self) -> \(bind: key))", as: PostgreSQL.JSON.Text?.self)
    }

    public func field(_ key: String, as _: String.Type) -> some SQL.Query.Expression<String?> {
        SQL.Expression("(\(self) ->> \(bind: key))", as: String?.self)
    }

    public func element(at index: Difference) -> some SQL.Query.Expression<PostgreSQL.JSON.Text?> {
        SQL.Expression("(\(self) -> \(raw: index.description))", as: PostgreSQL.JSON.Text?.self)
    }

    public func element(at index: Difference, as _: String.Type) -> some SQL.Query.Expression<String?> {
        SQL.Expression("(\(self) ->> \(raw: index.description))", as: String?.self)
    }

    public func value(at path: [String]) -> some SQL.Query.Expression<PostgreSQL.JSON.Text?> {
        SQL.Expression("(\(self) #> \(PostgreSQL.JSON.textArray(path)))", as: PostgreSQL.JSON.Text?.self)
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

extension SQL.Query.Expression where QueryValue == PostgreSQL.JSON.Text {
    public func decoded<Value: Codable>(as _: Value.Type) -> some SQL.Query.Expression<PostgreSQL.JSONB<Value>> {
        SQL.Expression("\(self)", as: PostgreSQL.JSONB<Value>.self)
    }
}

extension SQL.Query.Expression where QueryValue == PostgreSQL.JSON.Text? {
    public func decoded<Value: Codable>(as _: Value.Type) -> some SQL.Query.Expression<PostgreSQL.JSONB<Value>?> {
        SQL.Expression("\(self)", as: PostgreSQL.JSONB<Value>?.self)
    }
}
