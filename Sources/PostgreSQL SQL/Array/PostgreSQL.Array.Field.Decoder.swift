internal import Byte
internal import IETF_RFC_4122
internal import ISO_9075
public import SQL
internal import Time

extension PostgreSQL.Array.Field {
    struct Decoder {
        var field: PostgreSQL.Array<Element>.Field
    }
}

extension PostgreSQL.Array.Field.Decoder {
    private func value<Value>(
        _ convert: (ISO.`9075`.Value) throws(SQL.Query.Decoding.Error) -> Value?
    ) throws(SQL.Query.Decoding.Error) -> Value? {
        guard field.value != .null else { return nil }
        guard let value = try convert(field.value) else {
            throw .typeMismatch(expected: "\(Value.self), found \(field.value)")
        }
        return value
    }
}

extension PostgreSQL.Array.Field.Decoder: SQL.Query.Decoder {
    mutating func decode(_ columnType: [Byte].Type) throws(SQL.Query.Decoding.Error) -> [Byte]? {
        try value { value throws(SQL.Query.Decoding.Error) in
            switch value {
            case .blob(let bytes), .json(let bytes): return bytes
            case .text(let text): return try Self.bytea(text)
            default: return nil
            }
        }
    }

    mutating func decode(_ columnType: Double.Type) throws(SQL.Query.Decoding.Error) -> Double? {
        try value { value in
            switch value {
            case .double(let double): double
            case .int(let int): Double(int)
            case .decimal(let text), .text(let text): Self.double(text)
            default: nil
            }
        }
    }

    mutating func decode(_ columnType: Int64.Type) throws(SQL.Query.Decoding.Error) -> Int64? {
        try value { value in
            switch value {
            case .int(let int): int
            case .bool(let bool): bool ? 1 : 0
            case .decimal(let text): Int64(text)

            case .text(let text):
                switch text {
                case "t", "true": 1
                case "f", "false": 0
                default: Int64(text)
                }

            default: nil
            }
        }
    }

    mutating func decode(_ columnType: UInt64.Type) throws(SQL.Query.Decoding.Error) -> UInt64? {
        try decode(Int64.self).map { value throws(SQL.Query.Decoding.Error) in
            guard let unsigned = UInt64(exactly: value) else { throw .overflow("\(value) as UInt64") }
            return unsigned
        }
    }

    mutating func decode(_ columnType: String.Type) throws(SQL.Query.Decoding.Error) -> String? {
        try value { value in
            switch value {
            case .text(let text), .decimal(let text): text
            case .json(let bytes): String(decoding: bytes.map(\.underlying), as: UTF8.self)
            case .uuid(let uuid): String(uuid).lowercased()
            default: nil
            }
        }
    }

    mutating func decode(_ columnType: Bool.Type) throws(SQL.Query.Decoding.Error) -> Bool? {
        try decode(Int64.self).map { $0 != 0 }
    }

    mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? {
        try value { value throws(SQL.Query.Decoding.Error) in
            switch value {
            case .timestamp(let instant):
                return instant

            case .text(let text):
                do throws(ISO.`9075`.Value.Failure) {
                    return text.contains("T") ? try PostgreSQL.JSON.instant(text) : try ISO.`9075`.Literal.instant(text)
                } catch {
                    throw .dataCorrupted("\(text) as a timestamp")
                }

            default:
                return nil
            }
        }
    }

    mutating func decode(_ columnType: IETF.RFC.`4122`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`4122`.UUID? {
        try value { value throws(SQL.Query.Decoding.Error) in
            switch value {
            case .uuid(let uuid):
                return uuid

            case .text(let text):
                do {
                    return try IETF.RFC.`4122`.UUID(text)
                } catch {
                    throw .dataCorrupted("\(text) as a UUID")
                }

            default:
                return nil
            }
        }
    }

    mutating func decode(_ columnType: ISO.`9075`.Value.Type) throws(SQL.Query.Decoding.Error) -> ISO.`9075`.Value? {
        field.value == .null ? nil : field.value
    }
}

extension PostgreSQL.Array.Field.Decoder {
    static func double(_ text: String) -> Double? {
        switch text {
        case "Infinity": .infinity
        case "-Infinity": -.infinity
        case "NaN": .nan
        default: Double(text)
        }
    }

    static func bytea(_ text: String) throws(SQL.Query.Decoding.Error) -> [Byte] {
        guard text.hasPrefix("\\x"), text.count % 2 == 0 else { throw .dataCorrupted("\(text) as bytea") }
        let digits = Swift.Array(text.utf8.dropFirst(2))
        return try stride(from: 0, to: digits.count, by: 2).map { offset throws(SQL.Query.Decoding.Error) in
            guard let value = UInt8(String(decoding: digits[offset..<offset + 2], as: UTF8.self), radix: 16) else {
                throw .dataCorrupted("\(text) as bytea")
            }
            return Byte(value)
        }
    }
}
