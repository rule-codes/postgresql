public import Byte
internal import ISO_9075_Foundation
internal import JSON
internal import RFC_8259
public import SQL
internal import Time

extension PostgreSQL {
    public enum JSON {}
}

extension PostgreSQL.JSON {
    public static func buildArray<each Value: SQL.QueryExpression>(
        _ values: repeat each Value,
        format: Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression(
            "\(raw: format.rawValue)_build_array(\(fragments(repeat each values).joined(separator: ", ")))",
            as: [Byte].self
        )
    }

    /// A JSON or JSONB object of the key and value `pairs`: `jsonb_build_object`, `json_build_object`.
    public static func object<each Value: SQL.QueryExpression>(
        _ pairs: repeat (String, each Value),
        format: Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression(
            "\(raw: format.rawValue)_build_object(\(members(repeat each pairs).joined(separator: ", ")))",
            as: [Byte].self
        )
    }

    @available(*, deprecated, renamed: "object(_:format:)")
    public static func buildObject<each Value: SQL.QueryExpression>(
        _ pairs: repeat (String, each Value),
        format: Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        object(repeat each pairs, format: format)
    }

    public static func object(
        keys: [String],
        values: [String],
        format: Format = .jsonb
    ) -> some SQL.QueryExpression<[Byte]> {
        precondition(keys.count == values.count, "\(format.rawValue)_object needs exactly one value per key")
        return SQL.Expression(
            "\(raw: format.rawValue)_object(\(textArray(keys)), \(textArray(values)))",
            as: [Byte].self
        )
    }

    public static func row<T: SQL.Table>(_ table: T.Type) -> some SQL.QueryExpression<[Byte]> {
        SQL.Expression("row_to_json(\(table).*)", as: [Byte].self)
    }
}

extension PostgreSQL.JSON {
    static func textArray(_ elements: [String]) -> ISO.`9075`.Fragment {
        "\(PostgreSQL.Array<String>(elements))::text[]"
    }

    static func textArrayLiteral(_ elements: [String]) -> ISO.`9075`.Fragment {
        "\(text: "{" + elements.map(quotedArrayElement).joined(separator: ",") + "}")::text[]"
    }

    private static func quotedArrayElement(_ element: String) -> String {
        "\"" + element.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    }

    static func document(_ value: some Codable) -> ISO.`9075`.Fragment {
        "\(PostgreSQL.JSONB(value))::jsonb"
    }

    static func object(_ text: String) throws(SQL.QueryDecodingError) -> IETF.RFC.`8259`.Object {
        let parsed: JSON
        do throws(JSON.Error) {
            parsed = try JSON.parse(text)
        } catch {
            throw .dataCorrupted("\(text) is not a JSON object")
        }
        guard let object = parsed.value.object else { throw .dataCorrupted("\(text) is not a JSON object") }
        return object
    }

    static func instant(_ text: String) throws(ISO.`9075`.Value.Failure) -> Time.Instant {
        let time = text.firstIndex(of: "T").map { text[$0...] } ?? text[text.endIndex...]
        let sign = time.lastIndex { $0 == "+" || $0 == "-" }
        let local = sign.map { text[..<$0] } ?? text[...]
        let offset = try sign.map { index throws(ISO.`9075`.Value.Failure) in try offsetSeconds(text[index...]) } ?? 0
        let instant = try ISO.`9075`.Literal.instant(local.contains("T") ? String(local) : local + "T00:00:00")
        return Time.Instant(
            _unchecked: (),
            secondsSinceUnixEpoch: instant.secondsSinceUnixEpoch - offset,
            nanosecondFraction: instant.nanosecondFraction
        )
    }

    private static func offsetSeconds(_ offset: Substring) throws(ISO.`9075`.Value.Failure) -> Int64 {
        let fields: [Int?] = offset.dropFirst().split(separator: ":").map { Int($0) }
        guard (1...2).contains(fields.count), let hours = fields[0], let minutes = fields.count == 2 ? fields[1] : 0 else {
            throw ISO.`9075`.Value.Failure("\(offset) is not a time zone offset")
        }
        let seconds = Int64(hours) * 3_600 + Int64(minutes) * 60
        return offset.first == "-" ? -seconds : seconds
    }

    static func fragments<each Value: SQL.QueryExpression>(
        _ values: repeat each Value
    ) -> [ISO.`9075`.Fragment] {
        var fragments: [ISO.`9075`.Fragment] = []
        for value in repeat each values {
            fragments.append(value.queryFragment)
        }
        return fragments
    }

    static func members<each Value: SQL.QueryExpression>(
        _ pairs: repeat (String, each Value)
    ) -> [ISO.`9075`.Fragment] {
        var members: [ISO.`9075`.Fragment] = []
        for pair in repeat each pairs {
            members.append("\(bind: pair.0), \(pair.1)")
        }
        return members
    }
}
