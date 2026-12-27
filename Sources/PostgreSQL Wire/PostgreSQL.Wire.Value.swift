public import Byte
internal import IETF_RFC_9562
public import ISO_9075_2
internal import Time

extension PostgreSQL.Wire {
    public struct Value: Sendable, Hashable {
        public var kind: Kind
        public var format: Format
        public var bytes: [Byte]?

        public init(kind: Kind, format: Format, bytes: [Byte]?) {
            self.kind = kind
            self.format = format
            self.bytes = bytes
        }
    }
}

extension PostgreSQL.Wire.Value {
    static var epoch: Int64 { 946_684_800 }
}

extension PostgreSQL.Wire.Value {
    public init(_ value: ISO.`9075`.`2`.Value) throws(ISO.`9075`.`2`.Value.Failure) {
        switch value {
        case .null: self.init(kind: .unspecified, format: .binary, bytes: nil)
        case .bool(let bool): self.init(kind: .bool, format: .binary, bytes: [Byte(bitPattern: bool ? 1 : 0)])
        case .int(let int): self.init(kind: .int8, format: .binary, bytes: Self.big(int))
        case .double(let double): self.init(kind: .float8, format: .binary, bytes: Self.big(double.bitPattern))
        case .text(let text): self.init(kind: .text, format: .binary, bytes: [Byte](utf8: text))
        case .blob(let bytes): self.init(kind: .bytea, format: .binary, bytes: bytes)
        case .timestamp(let instant): self.init(kind: .timestamptz, format: .binary, bytes: Self.big(try Self.microseconds(instant)))
        case .uuid(let uuid): self.init(kind: .uuid, format: .binary, bytes: [Byte](bitPatterns: [UInt8](uuid)))
        case .json(let bytes): self.init(kind: .jsonb, format: .binary, bytes: [Byte(bitPattern: 1)] + bytes)

        case .decimal(let digits):
            guard Self.isDecimal(digits) else { throw ISO.`9075`.`2`.Value.Failure("\(digits) is not a decimal") }
            self.init(kind: .numeric, format: .text, bytes: [Byte](utf8: digits))

        case .array(let values, let kind): try self.init(array: values, of: kind)
        case .invalid(let failure): throw failure
        }
    }

    private init(array values: [ISO.`9075`.`2`.Value], of kind: ISO.`9075`.`2`.Value.Kind) throws(ISO.`9075`.`2`.Value.Failure) {
        let element: PostgreSQL.Wire.Kind
        let array: PostgreSQL.Wire.Kind
        switch kind {
        case .bool: (element, array) = (.bool, PostgreSQL.Wire.Kind.Array.bool)
        case .int: (element, array) = (.int8, PostgreSQL.Wire.Kind.Array.int8)
        case .double: (element, array) = (.float8, PostgreSQL.Wire.Kind.Array.float8)
        case .text: (element, array) = (.text, PostgreSQL.Wire.Kind.Array.text)
        case .blob: (element, array) = (.bytea, PostgreSQL.Wire.Kind.Array.bytea)
        case .uuid: (element, array) = (.uuid, PostgreSQL.Wire.Kind.Array.uuid)
        case .timestamp: (element, array) = (.timestamptz, PostgreSQL.Wire.Kind.Array.timestamptz)
        case .decimal, .json: throw ISO.`9075`.`2`.Value.Failure("PostgreSQL has no array binding for \(kind)")
        }
        var bytes: [Byte] = []
        bytes.appendWire(Int32(values.isEmpty ? 0 : 1))
        bytes.appendWire(Int32(values.contains(.null) ? 1 : 0))
        bytes.appendWire(element.oid)
        if !values.isEmpty {
            bytes.appendWire(try Self.length(values.count))
            bytes.appendWire(Int32(1))
        }
        for value in values {
            guard value != .null else {
                bytes.appendWire(Int32(-1))
                continue
            }
            let bound = try PostgreSQL.Wire.Value(value)
            guard bound.kind == element, let elementBytes = bound.bytes else {
                throw ISO.`9075`.`2`.Value.Failure("PostgreSQL arrays of \(kind) hold only \(kind) elements and NULL when bound")
            }
            bytes.appendWire(try Self.length(elementBytes.count))
            bytes.append(contentsOf: elementBytes)
        }
        self.init(kind: array, format: .binary, bytes: bytes)
    }

    public var value: ISO.`9075`.`2`.Value {
        get throws(ISO.`9075`.`2`.Value.Failure) {
            guard let bytes else { return .null }
            switch format {
            case .text: return try Self.text(bytes, kind: kind)
            case .binary: return try Self.binary(bytes, kind: kind)
            }
        }
    }
}

extension PostgreSQL.Wire.Value {
    static func big<Integer: FixedWidthInteger>(_ integer: Integer) -> [Byte] {
        var bytes: [Byte] = []
        bytes.appendWire(integer)
        return bytes
    }

    static func microseconds(_ instant: Time.Instant) throws(ISO.`9075`.`2`.Value.Failure) -> Int64 {
        let seconds = instant.seconds.subtractingReportingOverflow(epoch)
        let whole = seconds.partialValue.multipliedReportingOverflow(by: 1_000_000)
        let sum = whole.partialValue.addingReportingOverflow(Int64(instant.nanoseconds / 1_000))
        guard !seconds.overflow, !whole.overflow, !sum.overflow else {
            throw ISO.`9075`.`2`.Value.Failure("the instant \(instant.seconds) seconds from 1970 is outside the range of a timestamptz")
        }
        return sum.partialValue
    }

    private static func length(_ count: Int) throws(ISO.`9075`.`2`.Value.Failure) -> Int32 {
        guard let length = Int32(exactly: count) else {
            throw ISO.`9075`.`2`.Value.Failure("a length of \(count) is more than a PostgreSQL value holds")
        }
        return length
    }

    static func instant(microseconds: Int64) -> Time.Instant {
        let remainder = microseconds % 1_000_000
        let isBefore = remainder < 0
        return Time.Instant(
            _unchecked: (),
            secondsSinceUnixEpoch: epoch + microseconds / 1_000_000 - (isBefore ? 1 : 0),
            nanosecondFraction: Int32(isBefore ? remainder + 1_000_000 : remainder) * 1_000
        )
    }

    static func isDecimal(_ text: String) -> Bool {
        if text == "NaN" { return true }
        var rest = Substring(text).utf8
        skipSign(&rest)
        if rest.elementsEqual("Infinity".utf8) { return true }
        var hasDigits = skipDigits(&rest)
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            if skipDigits(&rest) { hasDigits = true }
        }
        guard hasDigits else { return false }
        if rest.first == UInt8(ascii: "e") || rest.first == UInt8(ascii: "E") {
            rest = rest.dropFirst()
            skipSign(&rest)
            guard skipDigits(&rest) else { return false }
        }
        return rest.isEmpty
    }

    private static func skipSign(_ text: inout Substring.UTF8View) {
        if text.first == UInt8(ascii: "+") || text.first == UInt8(ascii: "-") { text = text.dropFirst() }
    }

    private static func skipDigits(_ text: inout Substring.UTF8View) -> Bool {
        let rest = text.drop { 0x30...0x39 ~= $0 }
        defer { text = rest }
        return rest.startIndex != text.startIndex
    }

    private static func text(_ bytes: [Byte], kind: PostgreSQL.Wire.Kind) throws(ISO.`9075`.`2`.Value.Failure) -> ISO.`9075`.`2`.Value {
        let text = String(decoding: bytes, as: UTF8.self)
        switch kind {
        case .bool:
            switch text {
            case "t": return .bool(true)
            case "f": return .bool(false)
            default: throw ISO.`9075`.`2`.Value.Failure("\(text) is not a bool")
            }

        case .int2, .int4, .int8, .oid:
            guard let int = Int64(text) else { throw ISO.`9075`.`2`.Value.Failure("\(text) is not an integer") }
            return .int(int)

        case .numeric: return .decimal(text)
        case .json, .jsonb: return .json(bytes)

        case .uuid:
            do throws(IETF.RFC.`9562`.UUID.Error) {
                return .uuid(try IETF.RFC.`9562`.UUID(text))
            } catch {
                throw ISO.`9075`.`2`.Value.Failure("\(text) is not a UUID")
            }

        default: return .text(text)
        }
    }

    private static func binary(_ bytes: [Byte], kind: PostgreSQL.Wire.Kind) throws(ISO.`9075`.`2`.Value.Failure) -> ISO.`9075`.`2`.Value {
        var body = PostgreSQL.Wire.Body(bytes)
        do throws(PostgreSQL.Wire.Error) {
            let value: ISO.`9075`.`2`.Value
            switch kind {
            case .bool: value = .bool(try body.byte() != 0)
            case .int2: value = .int(Int64(try body.integer(Int16.self)))
            case .int4: value = .int(Int64(try body.integer(Int32.self)))
            case .oid: value = .int(Int64(try body.integer(UInt32.self)))
            case .int8: value = .int(try body.integer(Int64.self))
            case .float4: value = .double(Double(Float(bitPattern: try body.integer(UInt32.self))))
            case .float8: value = .double(Double(bitPattern: try body.integer(UInt64.self)))
            case .numeric: value = .decimal(try Self.numeric(&body))
            case .bytea: value = .blob(body.rest())

            case .date:
                let days = try body.integer(Int32.self)
                value = .timestamp(Time.Instant(secondsSinceUnixEpoch: epoch + Int64(days) * 86_400))

            case .timestamp, .timestamptz: value = .timestamp(instant(microseconds: try body.integer(Int64.self)))

            case .uuid:
                let raw = [UInt8](bitPatterns: body.rest())
                do throws(IETF.RFC.`9562`.UUID.Error) {
                    value = .uuid(try IETF.RFC.`9562`.UUID(raw))
                } catch {
                    throw .malformed("a UUID")
                }

            case .json: value = .json(body.rest())

            case .jsonb:
                guard try body.byte() == 1 else { throw .malformed("a jsonb version other than 1") }
                value = .json(body.rest())

            case .tsvector: value = .text(try Self.vector(&body))
            case .tsquery: value = .text(try Self.query(&body))

            default:
                value =
                    if let element = PostgreSQL.Wire.Kind.Array.element(of: kind) {
                        try Self.array(&body, of: element)
                    } else {
                        .text(String(decoding: body.rest(), as: UTF8.self))
                    }
            }
            try body.end()
            return value
        } catch {
            throw ISO.`9075`.`2`.Value.Failure("the binary \(kind.oid) of \(bytes.count) bytes: \(error)")
        }
    }

    private static func numeric(_ body: inout PostgreSQL.Wire.Body) throws(PostgreSQL.Wire.Error) -> String {
        let count = try body.integer(Int16.self)
        let weight = Int(try body.integer(Int16.self))
        let sign = try body.integer(UInt16.self)
        let scale = Int(try body.integer(UInt16.self))
        guard count >= 0 else { throw .malformed("a numeric of \(count) groups") }
        var groups: [Int16] = []
        for _ in 0..<count {
            let group = try body.integer(Int16.self)
            guard 0..<10_000 ~= group else { throw .malformed("a numeric group of \(group)") }
            groups.append(group)
        }
        func group(_ index: Int) -> Int16 { index >= 0 && index < groups.count ? groups[index] : 0 }
        func text(after sign: String) -> String {
            var digits = Swift.Array(sign.utf8)
            digits.append(contentsOf: String(weight < 0 ? 0 : group(0)).utf8)
            func append(_ group: Int16) {
                digits.append(UInt8(truncatingIfNeeded: 0x30 + group / 1_000))
                digits.append(UInt8(truncatingIfNeeded: 0x30 + group / 100 % 10))
                digits.append(UInt8(truncatingIfNeeded: 0x30 + group / 10 % 10))
                digits.append(UInt8(truncatingIfNeeded: 0x30 + group % 10))
            }
            var index = 1
            while index <= weight {
                append(group(index))
                index += 1
            }
            guard scale > 0 else { return String(decoding: digits, as: UTF8.self) }
            digits.append(UInt8(ascii: "."))
            let end = digits.count + scale
            index = weight + 1
            while digits.count < end {
                append(group(index))
                index += 1
            }
            return String(decoding: digits.prefix(end), as: UTF8.self)
        }
        switch sign {
        case 0x0000: return text(after: "")
        case 0x4000: return text(after: "-")
        case 0xC000: return "NaN"
        case 0xD000: return "Infinity"
        case 0xF000: return "-Infinity"
        default: throw .malformed("the numeric sign \(sign)")
        }
    }

    private static func array(
        _ body: inout PostgreSQL.Wire.Body,
        of element: PostgreSQL.Wire.Kind
    ) throws(PostgreSQL.Wire.Error) -> ISO.`9075`.`2`.Value {
        let dimensions = try body.integer(Int32.self)
        _ = try body.integer(Int32.self)
        _ = try body.integer(UInt32.self)
        guard dimensions >= 0, dimensions <= 6 else { throw .malformed("an array of \(dimensions) dimensions") }
        var sizes: [UInt32] = []
        for _ in 0..<Int(dimensions) {
            let size = try body.integer(Int32.self)
            guard size >= 0 else { throw .malformed("an array dimension of \(size)") }
            sizes.append(UInt32(size))
            _ = try body.integer(Int32.self)
        }
        let kind = Self.kind(of: element)
        func values(_ sizes: ArraySlice<UInt32>) throws(PostgreSQL.Wire.Error) -> ISO.`9075`.`2`.Value {
            guard let size = sizes.first else {
                guard let bytes = try body.value() else { return .null }
                do throws(ISO.`9075`.`2`.Value.Failure) {
                    return try binary(bytes, kind: element)
                } catch {
                    throw .malformed(error.description)
                }
            }
            var parts: [ISO.`9075`.`2`.Value] = []
            for _ in 0..<size { parts.append(try values(sizes.dropFirst())) }
            return .array(parts, of: kind)
        }
        return sizes.isEmpty ? .array([], of: kind) : try values(sizes[...])
    }

    private static func kind(of element: PostgreSQL.Wire.Kind) -> ISO.`9075`.`2`.Value.Kind {
        switch element {
        case .bool: .bool
        case .int2, .int4, .int8, .oid: .int
        case .float4, .float8: .double
        case .numeric: .decimal
        case .bytea: .blob
        case .date, .timestamp, .timestamptz: .timestamp
        case .uuid: .uuid
        case .json, .jsonb: .json
        default: .text
        }
    }

    private static func vector(_ body: inout PostgreSQL.Wire.Body) throws(PostgreSQL.Wire.Error) -> String {
        let count = try body.integer(Int32.self)
        guard count >= 0 else { throw .malformed("a tsvector of \(count) lexemes") }
        var lexemes: [String] = []
        for _ in 0..<Int(count) {
            var lexeme = quoted(lexeme: try body.string())
            let positions = try body.integer(UInt16.self)
            var marks: [String] = []
            for _ in 0..<Int(positions) {
                let position = try body.integer(UInt16.self)
                marks.append("\(position & 0x3FFF)" + weight(Int(position >> 14)))
            }
            if !marks.isEmpty { lexeme += ":" + marks.joined(separator: ",") }
            lexemes.append(lexeme)
        }
        return lexemes.joined(separator: " ")
    }

    private static func query(_ body: inout PostgreSQL.Wire.Body) throws(PostgreSQL.Wire.Error) -> String {
        let count = try body.integer(Int32.self)
        guard count >= 0 else { throw .malformed("a tsquery of \(count) items") }
        guard count > 0 else { return "" }
        var remaining = Int(count)
        func item() throws(PostgreSQL.Wire.Error) -> (text: String, priority: Int) {
            guard remaining > 0 else { throw .malformed("a tsquery operator without its operands") }
            remaining -= 1
            switch try body.byte() {
            case 1:
                let weights = try body.byte()
                let prefix = try body.byte()
                var text = quoted(lexeme: try body.string())
                let marks =
                    (prefix != 0 ? "*" : "")
                    + [8, 4, 2, 1].filter { weights & $0 != 0 }.map { mark in
                        mark == 8 ? "A" : mark == 4 ? "B" : mark == 2 ? "C" : "D"
                    }.joined()
                if !marks.isEmpty { text += ":" + marks }
                return (text, 5)

            case 2:
                let operation = try body.byte()
                switch operation {
                case 1:
                    let operand = try item()
                    return ("!" + (operand.priority < 4 ? "( \(operand.text) )" : operand.text), 4)

                case 2, 3, 4:
                    let distance = operation == 4 ? try body.integer(Int16.self) : 0
                    let (symbol, priority) =
                        switch operation {
                        case 2: (" & ", 2)
                        case 3: (" | ", 1)
                        default: (distance == 1 ? " <-> " : " <\(distance)> ", 3)
                        }
                    let right = try item()
                    let left = try item()
                    let l = left.priority < priority ? "( \(left.text) )" : left.text
                    let r = right.priority <= priority ? "( \(right.text) )" : right.text
                    return (l + symbol + r, priority)

                default:
                    throw .malformed("the tsquery operator \(operation)")
                }

            case let type:
                throw .malformed("the tsquery item type \(type)")
            }
        }
        let query = try item()
        guard remaining == 0 else { throw .malformed("a tsquery of \(remaining) items too many") }
        return query.text
    }

    private static func weight(_ bits: Int) -> String {
        switch bits {
        case 3: "A"
        case 2: "B"
        case 1: "C"
        default: ""
        }
    }

    private static func quoted(lexeme: String) -> String {
        var text: [UInt8] = []
        text.reserveCapacity(lexeme.utf8.count + 2)
        text.append(UInt8(ascii: "'"))
        for byte in lexeme.utf8 {
            if byte == UInt8(ascii: "\\") || byte == UInt8(ascii: "'") { text.append(byte) }
            text.append(byte)
        }
        text.append(UInt8(ascii: "'"))
        return String(decoding: text, as: UTF8.self)
    }
}
