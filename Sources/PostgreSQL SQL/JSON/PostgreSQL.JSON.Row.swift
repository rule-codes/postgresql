public import Byte
public import IETF_RFC_4122
internal import IETF_RFC_8259
internal import ISO_9075_Foundation
internal import JSON
public import SQL
public import Time

extension PostgreSQL.JSON {
    public struct Row {
        var values: IndexingIterator<[IETF.RFC.`8259`.Value?]>

        init<On: SQL.Table>(_ object: IETF.RFC.`8259`.Object, as _: On.Type) {
            self.values = On.TableColumns.all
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
        try next { value in value.string ?? JSON(value).serialize(keys: true ? .sorted : .preserved) }
    }

    public mutating func decode(_ columnType: Bool.Type) throws(SQL.Query.Decoding.Error) -> Bool? {
        try next { $0.bool }
    }

    public mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? {
        guard let text = try next({ $0.string }) else { return nil }
        do throws(ISO.`9075`.Value.Failure) {
            return try PostgreSQL.JSON.instant(text)
        } catch {
            throw .dataCorrupted("\(text) as a timestamp: \(error)")
        }
    }

    public mutating func decode(_ columnType: IETF.RFC.`4122`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`4122`.UUID? {
        guard let text = try next({ $0.string }) else { return nil }
        do {
            return try IETF.RFC.`4122`.UUID(text)
        } catch {
            throw .dataCorrupted("\(text) as a UUID")
        }
    }
}
