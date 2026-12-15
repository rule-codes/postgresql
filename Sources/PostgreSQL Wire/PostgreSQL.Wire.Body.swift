public import Byte

extension PostgreSQL.Wire {
    struct Body {
        let bytes: [Byte]
        var position: Int

        init(_ bytes: [Byte]) {
            self.bytes = bytes
            self.position = 0
        }
    }
}

extension PostgreSQL.Wire.Body {
    var remaining: Int { bytes.count - position }

    var isEmpty: Bool { position == bytes.count }

    mutating func byte() throws(PostgreSQL.Wire.Error) -> UInt8 {
        guard remaining >= 1 else { throw .malformed("a byte past the end of the message") }
        defer { position += 1 }
        return bytes[position].bitPattern
    }

    mutating func integer<Integer: FixedWidthInteger>(_: Integer.Type) throws(PostgreSQL.Wire.Error) -> Integer {
        let width = Integer.bitWidth / 8
        guard remaining >= width else { throw .malformed("an integer of \(width) bytes past the end of the message") }
        var value: Integer = 0
        for offset in 0..<width {
            value = value << 8 | Integer(truncatingIfNeeded: bytes[position + offset].bitPattern)
        }
        position += width
        return value
    }

    mutating func bytes(_ count: Int) throws(PostgreSQL.Wire.Error) -> [Byte] {
        guard count >= 0, remaining >= count else { throw .malformed("\(count) bytes past the end of the message") }
        defer { position += count }
        return Swift.Array(bytes[position..<position + count])
    }

    mutating func value() throws(PostgreSQL.Wire.Error) -> [Byte]? {
        let length = try integer(Int32.self)
        if length == -1 { return nil }
        guard length >= 0 else { throw .malformed("a value of length \(length)") }
        return try bytes(Int(length))
    }

    mutating func rest() -> [Byte] {
        defer { position = bytes.count }
        return Swift.Array(bytes[position...])
    }

    mutating func string() throws(PostgreSQL.Wire.Error) -> String {
        guard let end = bytes[position...].firstIndex(where: { $0.bitPattern == 0 }) else {
            throw .malformed("a string with no zero byte")
        }
        defer { position = end + 1 }
        return String(decoding: bytes[position..<end], as: UTF8.self)
    }

    func end() throws(PostgreSQL.Wire.Error) {
        guard isEmpty else { throw .malformed("\(remaining) bytes after the end of the message") }
    }
}
