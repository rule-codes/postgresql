public import Byte
internal import IETF_RFC_8259
public import IETF_RFC_9562
public import ISO_9075_2
internal import JSON
public import SQL
public import Time

extension PostgreSQL.JSON {
    public struct Row {
        var values: IndexingIterator<[IETF.RFC.`8259`.Value?]>

        init<On: SQL.Table>(_ object: IETF.RFC.`8259`.Object, as _: On.Type) {
            self.values = On.Definition.all
                .map { column -> IETF.RFC.`8259`.Value? in
                    guard let value = object[column.name], !value.isNull else { return nil }
                    return value
                }
                .makeIterator()
        }
    }
}

extension PostgreSQL.JSON.Row {
    public init<On: SQL.Table>(_ text: String, as table: On.Type) throws(SQL.Query.Decoding.Error) {
        self.init(try PostgreSQL.JSON.object(text), as: table)
    }
}

extension PostgreSQL.JSON.Row {
    mutating func next() throws(SQL.Query.Decoding.Error) -> IETF.RFC.`8259`.Value? {
        guard let value = values.next() else { throw .missingRequiredColumn }
        return value
    }

    mutating func next<Value>(
        _ convert: (IETF.RFC.`8259`.Value) -> Value?
    ) throws(SQL.Query.Decoding.Error) -> Value? {
        guard let value = try next() else { return nil }
        guard let converted = convert(value) else { throw .typeMismatch(expected: "\(Value.self), found \(value)") }
        return converted
    }
}

extension PostgreSQL.JSON.Row: SQL.Query.Decoder {
    public mutating func decode(_ columnType: [Byte].Type) throws(SQL.Query.Decoding.Error) -> [Byte]? {
        guard let text = try next({ $0.string }) else { return nil }
        let digits = Array(text.utf8.dropFirst(2))
        guard text.hasPrefix("\\x"), digits.count % 2 == 0 else { throw .dataCorrupted("\(text) as bytea") }
        return try stride(from: 0, to: digits.count, by: 2).map { offset throws(SQL.Query.Decoding.Error) in
            guard let value = UInt8(String(decoding: digits[offset..<offset + 2], as: UTF8.self), radix: 16) else {
                throw .dataCorrupted("\(text) as bytea")
            }
            return Byte(bitPattern: value)
        }
    }

    public mutating func decode(_ columnType: Double.Type) throws(SQL.Query.Decoding.Error) -> Double? {
        try next { $0.number?.double }
    }

    public mutating func decode(_ columnType: Int64.Type) throws(SQL.Query.Decoding.Error) -> Int64? {
        try next { value in value.number?.int64 ?? value.bool.map { $0 ? 1 : 0 } }
    }

    public mutating func decode(_ columnType: UInt64.Type) throws(SQL.Query.Decoding.Error) -> UInt64? {
        try next { $0.number?.uint64 }
    }

    public mutating func decode(_ columnType: String.Type) throws(SQL.Query.Decoding.Error) -> String? {
        try next { value in value.string ?? JSON(value).serialize(keys: .sorted) }
    }

    public mutating func decode(_ columnType: Bool.Type) throws(SQL.Query.Decoding.Error) -> Bool? {
        try next { $0.bool }
    }

    public mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? {
        guard let text = try next({ $0.string }) else { return nil }
        do throws(ISO.`9075`.`2`.Value.Failure) {
            return try PostgreSQL.JSON.instant(text)
        } catch {
            throw .dataCorrupted("\(text) as a timestamp: \(error)")
        }
    }

    public mutating func decode(_ columnType: ISO.`9075`.`2`.Value.Type) throws(SQL.Query.Decoding.Error) -> ISO.`9075`.`2`.Value? {
        guard let value = try next() else { return nil }
        guard value.array != nil else { return .text(value.string ?? JSON(value).serialize(keys: .sorted)) }
        return Self.value(value)
    }

    private static func value(_ value: IETF.RFC.`8259`.Value) -> ISO.`9075`.`2`.Value {
        switch value {
        case .null: return .null
        case .bool(let bool): return .bool(bool)
        case .number(let number): return .decimal(number.description)
        case .string(let string): return .text(string)
        case .object: return .json(JSON(value).serialize(keys: .sorted).utf8.map(Byte.init(bitPattern:)))

        case .array(let elements):
            let values = elements.map(Self.value)
            return .array(values, of: values.lazy.compactMap(Self.kind).first ?? .text)
        }
    }

    private static func kind(_ value: ISO.`9075`.`2`.Value) -> ISO.`9075`.`2`.Value.Kind? {
        switch value {
        case .bool: .bool
        case .decimal: .decimal
        case .text: .text
        case .json: .json
        case .array(_, let kind): kind
        default: nil
        }
    }

    public mutating func decode(_ columnType: IETF.RFC.`9562`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`9562`.UUID? {
        guard let text = try next({ $0.string }) else { return nil }
        do {
            return try IETF.RFC.`9562`.UUID(text)
        } catch {
            throw .dataCorrupted("\(text) as a UUID")
        }
    }
}

extension PostgreSQL.JSON.Row: Swift.Sendable {}
