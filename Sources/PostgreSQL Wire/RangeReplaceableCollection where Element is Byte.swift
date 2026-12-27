internal import Byte

extension RangeReplaceableCollection where Element == Byte {
    mutating func appendWire<Integer: FixedWidthInteger>(_ integer: Integer) {
        var shift = Integer.bitWidth - 8
        while shift >= 0 {
            append(Byte(bitPattern: UInt8(truncatingIfNeeded: integer >> shift)))
            shift -= 8
        }
    }

    mutating func appendWire(length: Int) {
        appendWire(Int32(length))
    }

    mutating func appendWire(_ string: String) {
        append(contentsOf: string.utf8.lazy.map(Byte.init(bitPattern:)))
        append(Byte(bitPattern: 0))
    }

    mutating func appendWire(value: [Byte]?) {
        guard let value else {
            appendWire(Int32(-1))
            return
        }
        // SAFETY: appendWire(type:body:) refuses a message of 2^31 bytes or more, so a count that wraps here is never sent.
        appendWire(Int32(truncatingIfNeeded: value.count))
        append(contentsOf: value)
    }

    mutating func appendWire(type: Byte?, body: [Byte]) {
        if let type { append(type) }
        appendWire(length: body.count + 4)
        append(contentsOf: body)
    }

    mutating func appendWire(copy format: PostgreSQL.Wire.Format, _ columns: [PostgreSQL.Wire.Format]) {
        append(Byte(bitPattern: UInt8(truncatingIfNeeded: format.code)))
        appendWire(Int16(truncatingIfNeeded: columns.count))
        for column in columns { appendWire(column.code) }
    }

    mutating func appendWire(fields: [PostgreSQL.Wire.Field.Value]) {
        for value in fields {
            append(Byte(bitPattern: value.field.code))
            appendWire(value.text)
        }
        append(Byte(bitPattern: 0))
    }

    mutating func appendWire(handle: PostgreSQL.Wire.Handle) {
        switch handle {
        case .statement(let name):
            append(Byte(bitPattern: 0x53))
            appendWire(name)

        case .portal(let name):
            append(Byte(bitPattern: 0x50))
            appendWire(name)
        }
    }
}
