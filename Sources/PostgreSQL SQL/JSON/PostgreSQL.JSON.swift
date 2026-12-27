internal import IETF_RFC_8259
internal import ISO_9075_2
internal import JSON
public import SQL
internal import Time

extension PostgreSQL {
    public enum JSON {}
}

extension PostgreSQL.JSON {
    public static func buildArray<each Value: SQL.Query.Expression>(
        _ values: repeat each Value,
        format: Format = .jsonb
    ) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression(
            "\(raw: format.rawValue)_build_array(\([ISO.`9075`.`2`.Fragment](of: repeat each values).joined(separator: ", ")))",
            as: PostgreSQL.JSON.Text.self
        )
    }

    public static func object<each Value: SQL.Query.Expression>(
        _ pairs: repeat (String, each Value),
        format: Format = .jsonb
    ) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression(
            "\(raw: format.rawValue)_build_object(\(members(repeat each pairs).joined(separator: ", ")))",
            as: PostgreSQL.JSON.Text.self
        )
    }

    public static func object(
        keys: [String],
        values: [String],
        format: Format = .jsonb
    ) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        return SQL.Expression(
            "\(raw: format.rawValue)_object(\(textArray(keys)), \(textArray(values)))",
            as: PostgreSQL.JSON.Text.self
        )
    }

    public static func row<T: SQL.Table>(_ table: T.Type) -> some SQL.Query.Expression<PostgreSQL.JSON.Text> {
        SQL.Expression("row_to_json(\(table).*)", as: PostgreSQL.JSON.Text.self)
    }
}

extension PostgreSQL.JSON {
    static func textArray(_ elements: [String]) -> ISO.`9075`.`2`.Fragment {
        "\(PostgreSQL.Array<String>(elements))::text[]"
    }

    static func textArrayLiteral(_ elements: [String]) -> ISO.`9075`.`2`.Fragment {
        "\(text: "{" + elements.map(quotedArrayElement).joined(separator: ",") + "}")::text[]"
    }

    private static func quotedArrayElement(_ element: String) -> String {
        "\"" + element.escaped([0x22, 0x5C], by: 0x5C) + "\""
    }

    static func document(_ value: some Codable) -> ISO.`9075`.`2`.Fragment {
        "\(PostgreSQL.JSONB(value))::jsonb"
    }

    static func object(_ text: String) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`8259`.Object {
        let parsed: JSON
        do throws(JSON.Error) {
            parsed = try JSON.parse(text)
        } catch {
            throw .dataCorrupted("\(text) is not a JSON object")
        }
        guard let object = parsed.value.object else { throw .dataCorrupted("\(text) is not a JSON object") }
        return object
    }

    static func instant(_ text: String) throws(ISO.`9075`.`2`.Value.Failure) -> Time.Instant {
        let time = text.utf8.drop { $0 != 0x54 && $0 != 0x20 }
        let offset = time.drop { $0 != 0x2B && $0 != 0x2D }
        let local = Substring(text.utf8.dropLast(offset.count))
        let instant = try ISO.`9075`.`2`.Literal.instant(time.isEmpty ? local + "T00:00:00" : local)
        guard !offset.isEmpty else { return instant }
        let seconds = try offsetSeconds(Substring(offset))
        do throws(Time.Instant.Error) {
            return try instant.advanced(exactly: .seconds(0 &- seconds))
        } catch {
            throw ISO.`9075`.`2`.Value.Failure("\(text) is not a timestamp: \(error)")
        }
    }

    private static func offsetSeconds(_ offset: Substring) throws(ISO.`9075`.`2`.Value.Failure) -> Int64 {
        let parts = offset.dropFirst().split(separator: ":", omittingEmptySubsequences: false)
        let fields = parts.compactMap { UInt8($0) }
        guard fields.count == parts.count, fields.count <= 3 else {
            throw ISO.`9075`.`2`.Value.Failure("\(offset) is not a time zone offset")
        }
        var seconds: Int64 = 0
        for (field, unit) in zip(fields, [3_600, 60, 1] as [Int64]) {
            seconds &+= Int64(field) &* unit
        }
        return offset.first == "-" ? 0 &- seconds : seconds
    }

    static func members<each Value: SQL.Query.Expression>(
        _ pairs: repeat (String, each Value)
    ) -> [ISO.`9075`.`2`.Fragment] {
        var members: [ISO.`9075`.`2`.Fragment] = []
        repeat members.append("\(bind: (each pairs).0), \((each pairs).1)")
        return members
    }
}
