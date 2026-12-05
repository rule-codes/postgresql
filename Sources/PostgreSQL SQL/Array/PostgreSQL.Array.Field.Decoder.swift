internal import Byte
internal import ISO_9075_Foundation
internal import IETF_RFC_4122
public import SQL
internal import Time

extension PostgreSQL.Array.Field {
    struct Decoder {
        var field: PostgreSQL.Array<Element>.Field
    }
}

extension PostgreSQL.Array.Field.Decoder {
    private func text() -> String? {
        switch field {
        case .null: nil
        case .text(let text): text
        }
    }

    private func parsed<Value>(
        _ parse: (String) -> Value?,
        as _: Value.Type
    ) throws(SQL.Query.Decoding.Error) -> Value? {
        guard let text = text() else { return nil }
        guard let value = parse(text) else { throw .typeMismatch(expected: "\(Value.self), found \(text)") }
        return value
    }
}

extension PostgreSQL.Array.Field.Decoder: SQL.Query.Decoder {
    mutating func decode(_ columnType: [Byte].Type) throws(SQL.Query.Decoding.Error) -> [Byte]? {
        guard let text = text() else { return nil }
        guard text.hasPrefix("\\x"), text.count % 2 == 0 else { throw .dataCorrupted("\(text) as bytea") }
        let digits = Swift.Array(text.utf8.dropFirst(2))
        return try stride(from: 0, to: digits.count, by: 2).map { offset throws(SQL.Query.Decoding.Error) in
            guard let value = UInt8(String(decoding: digits[offset..<offset + 2], as: UTF8.self), radix: 16) else {
                throw .dataCorrupted("\(text) as bytea")
            }
            return Byte(value)
        }
    }

    mutating func decode(_ columnType: Double.Type) throws(SQL.Query.Decoding.Error) -> Double? {
        try parsed(Double.init, as: Double.self)
    }

    mutating func decode(_ columnType: Int64.Type) throws(SQL.Query.Decoding.Error) -> Int64? {
        try parsed(
            { text in
                switch text {
                case "t", "true": 1
                case "f", "false": 0
                default: Int64(text)
                }
            },
            as: Int64.self
        )
    }

    mutating func decode(_ columnType: UInt64.Type) throws(SQL.Query.Decoding.Error) -> UInt64? {
        try parsed(UInt64.init, as: UInt64.self)
    }

    mutating func decode(_ columnType: String.Type) throws(SQL.Query.Decoding.Error) -> String? {
        text()
    }

    mutating func decode(_ columnType: Bool.Type) throws(SQL.Query.Decoding.Error) -> Bool? {
        try decode(Int64.self).map { $0 != 0 }
    }

    mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? {
        guard let text = text() else { return nil }
        do {
            return try ISO.`9075`.Literal.instant(text)
        } catch {
            throw .dataCorrupted("\(text) as a timestamp")
        }
    }

    mutating func decode(_ columnType: IETF.RFC.`4122`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`4122`.UUID? {
        guard let text = text() else { return nil }
        do {
            return try IETF.RFC.`4122`.UUID(text)
        } catch {
            throw .dataCorrupted("\(text) as a UUID")
        }
    }
}
