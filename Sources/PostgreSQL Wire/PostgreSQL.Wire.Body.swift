public import Byte

extension PostgreSQL.Wire {
    struct Body {
        private let bytes: [Byte]
        private var position: Int

        init(_ bytes: [Byte]) {
            self.bytes = bytes
            self.position = 0
        }
    }
}

extension PostgreSQL.Wire.Body {
    private var remaining: Int { bytes.count - position }

    private var unread: ArraySlice<Byte> { bytes[position...] }

    private mutating func next(_ count: Int) -> Range<Int>? {
        guard count >= 0, count <= remaining else { return nil }
        let start = position
        position += count
        return start..<position
    }

    mutating func byte() throws(PostgreSQL.Wire.Error) -> UInt8 {
        guard let range = next(1) else { throw .malformed("a byte past the end of the message") }
        return bytes[range.lowerBound].bitPattern
    }

    mutating func integer<Integer: FixedWidthInteger>(_: Integer.Type) throws(PostgreSQL.Wire.Error) -> Integer {
        let width = Integer.bitWidth / 8
        guard let range = next(width) else { throw .malformed("an integer of \(width) bytes past the end of the message") }
        var value: Integer = 0
        for index in range { value = value << 8 | Integer(truncatingIfNeeded: bytes[index].bitPattern) }
        return value
    }

    mutating func value() throws(PostgreSQL.Wire.Error) -> [Byte]? {
        let length = try integer(Int32.self)
        if length == -1 { return nil }
        guard length >= 0 else { throw .malformed("a value of length \(length)") }
        return try bytes(Int(length))
    }

    mutating func bytes(_ count: Int) throws(PostgreSQL.Wire.Error) -> [Byte] {
        guard let range = next(count) else { throw .malformed("\(count) bytes past the end of the message") }
        return Swift.Array(bytes[range])
    }

    mutating func rest() -> [Byte] {
        defer { position = bytes.count }
        return Swift.Array(unread)
    }

    mutating func string() throws(PostgreSQL.Wire.Error) -> String {
        let text = unread.prefix { $0.bitPattern != 0 }
        guard text.endIndex < bytes.count else { throw .malformed("a string with no zero byte") }
        position = text.endIndex + 1
        return String(decoding: text, as: UTF8.self)
    }

    func end() throws(PostgreSQL.Wire.Error) {
        guard position == bytes.count else { throw .malformed("\(remaining) bytes after the end of the message") }
    }
}
