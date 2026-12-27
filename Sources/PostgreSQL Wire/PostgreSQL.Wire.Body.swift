public import Byte

extension PostgreSQL.Wire {
    struct Body {
        private var bytes: ArraySlice<Byte>

        init(_ bytes: [Byte]) {
            self.bytes = bytes[...]
        }
    }
}

extension PostgreSQL.Wire.Body {
    mutating func byte() throws(PostgreSQL.Wire.Error) -> UInt8 {
        guard let byte = bytes.popFirst() else { throw .malformed("a byte past the end of the message") }
        return byte.bitPattern
    }

    mutating func integer<Integer: FixedWidthInteger>(_: Integer.Type) throws(PostgreSQL.Wire.Error) -> Integer {
        try take(Integer.bitWidth / 8).reduce(0) { $0 << 8 | Integer(truncatingIfNeeded: $1.bitPattern) }
    }

    mutating func bytes(_ count: Int) throws(PostgreSQL.Wire.Error) -> [Byte] {
        Swift.Array(try take(count))
    }

    private mutating func take(_ count: Int) throws(PostgreSQL.Wire.Error) -> ArraySlice<Byte> {
        guard count >= 0, count <= bytes.count else { throw .malformed("\(count) bytes past the end of the message") }
        defer { bytes = bytes.dropFirst(count) }
        return bytes.prefix(count)
    }

    mutating func value() throws(PostgreSQL.Wire.Error) -> [Byte]? {
        let length = try integer(Int32.self)
        if length == -1 { return nil }
        guard length >= 0 else { throw .malformed("a value of length \(length)") }
        return try bytes(Int(length))
    }

    mutating func rest() -> [Byte] {
        defer { bytes = [] }
        return Swift.Array(bytes)
    }

    mutating func string() throws(PostgreSQL.Wire.Error) -> String {
        let text = bytes.prefix { $0.bitPattern != 0 }
        guard text.count < bytes.count else { throw .malformed("a string with no zero byte") }
        bytes = bytes.dropFirst(text.count).dropFirst()
        return String(decoding: text, as: UTF8.self)
    }

    func end() throws(PostgreSQL.Wire.Error) {
        guard bytes.isEmpty else { throw .malformed("\(bytes.count) bytes after the end of the message") }
    }
}
