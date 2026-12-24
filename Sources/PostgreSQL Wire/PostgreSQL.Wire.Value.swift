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
    static let epoch: Int64 = 946_684_800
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
        case .timestamp(let instant): self.init(kind: .timestamptz, format: .binary, bytes: Self.big(Self.microseconds(instant)))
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
        switch kind {
        case .bool: element = .bool
        case .int: element = .int8
        case .double: element = .float8
        case .text: element = .text
        case .blob: element = .bytea
        case .uuid: element = .uuid
        case .timestamp: element = .timestamptz
        case .decimal, .json: throw ISO.`9075`.`2`.Value.Failure("PostgreSQL has no array binding for \(kind)")
        }
        var bytes: [Byte] = []
        bytes.appendWire(Int32(values.isEmpty ? 0 : 1))
        bytes.appendWire(Int32(values.contains(.null) ? 1 : 0))
        bytes.appendWire(element.oid)
        if !values.isEmpty {
            bytes.appendWire(Int32(values.count))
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
            bytes.appendWire(value: elementBytes)
        }
        guard let array = PostgreSQL.Wire.Kind.Array.of(element) else {
            throw ISO.`9075`.`2`.Value.Failure("PostgreSQL has no array binding for \(kind)")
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

    static func microseconds(_ instant: Time.Instant) -> Int64 {
        (instant.seconds - epoch) * 1_000_000 + Int64(instant.nanoseconds / 1_000)
    }

    static func instant(microseconds: Int64) -> Time.Instant {
        let (seconds, remainder) = microseconds.quotientAndRemainder(dividingBy: 1_000_000)
        return Time.Instant(
            _unchecked: (),
            secondsSinceUnixEpoch: epoch + seconds - (remainder < 0 ? 1 : 0),
            nanosecondFraction: Int32((remainder < 0 ? remainder + 1_000_000 : remainder) * 1_000)
        )
    }

    static func isDecimal(_ text: String) -> Bool {
        var characters = Substring(text)
        if characters == "NaN" { return true }
        if characters.first == "+" || characters.first == "-" { characters.removeFirst() }
        if characters == "Infinity" { return true }
        var whole = 0
        var fraction = 0
        while let first = characters.first, first.isASCII, first.isNumber {
            whole += 1
            characters.removeFirst()
        }
        if characters.first == "." {
            characters.removeFirst()
            while let first = characters.first, first.isASCII, first.isNumber {
                fraction += 1
                characters.removeFirst()
            }
        }
        guard whole + fraction > 0 else { return false }
        if characters.first == "e" || characters.first == "E" {
            characters.removeFirst()
            if characters.first == "+" || characters.first == "-" { characters.removeFirst() }
            var exponent = 0
            while let first = characters.first, first.isASCII, first.isNumber {
                exponent += 1
                characters.removeFirst()
            }
            guard exponent > 0 else { return false }
        }
        return characters.isEmpty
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
            case .date: value = .timestamp(Time.Instant(secondsSinceUnixEpoch: epoch + Int64(try body.integer(Int32.self)) * 86_400))
            case .timestamp, .timestamptz: value = .timestamp(instant(microseconds: try body.integer(Int64.self)))

            case .uuid:
                let raw = [UInt8](bitPatterns: try body.bytes(16))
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
            throw ISO.`9075`.`2`.Value.Failure("the binary \(kind.oid) of \(bytes.count) bytes: \(error.text)")
        }
    }

    private static func numeric(_ body: inout PostgreSQL.Wire.Body) throws(PostgreSQL.Wire.Error) -> String {
        let count = try body.integer(Int16.self)
        let weight = Int(try body.integer(Int16.self))
        let sign = try body.integer(UInt16.self)
        let scale = Int(try body.integer(UInt16.self))
        guard count >= 0 else { throw .malformed("a numeric of \(count) groups") }
        var groups: [Int16] = []
        for _ in 0..<Int(count) { groups.append(try body.integer(Int16.self)) }
        func group(_ index: Int) -> Int16 { groups.indices.contains(index) ? groups[index] : 0 }
        func padded(_ value: Int16) -> String {
            let digits = String(value)
            return String(repeating: "0", count: 4 - digits.count) + digits
        }
        func text() -> String {
            var text = weight < 0 ? "0" : String(group(0))
            var whole = 1
            while whole <= weight {
                text += padded(group(whole))
                whole += 1
            }
            guard scale > 0 else { return text }
            var fraction = ""
            var index = weight + 1
            while fraction.count < scale {
                fraction += padded(group(index))
                index += 1
            }
            return text + "." + fraction.prefix(scale)
        }
        switch sign {
        case 0x0000: return text()
        case 0x4000: return "-" + text()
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
        var sizes: [Int] = []
        for _ in 0..<Int(dimensions) {
            let size = try body.integer(Int32.self)
            guard size >= 0 else { throw .malformed("an array dimension of \(size)") }
            sizes.append(Int(size))
            _ = try body.integer(Int32.self)
        }
        let kind = Self.kind(of: element)
        func values(_ dimension: Int) throws(PostgreSQL.Wire.Error) -> ISO.`9075`.`2`.Value {
            guard dimension < sizes.count else {
                guard let bytes = try body.value() else { return .null }
                do throws(ISO.`9075`.`2`.Value.Failure) {
                    return try binary(bytes, kind: element)
                } catch {
                    throw .malformed(error.description)
                }
            }
            var parts: [ISO.`9075`.`2`.Value] = []
            for _ in 0..<sizes[dimension] { parts.append(try values(dimension + 1)) }
            return .array(parts, of: kind)
        }
        return sizes.isEmpty ? .array([], of: kind) : try values(0)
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
        "'" + lexeme.replacing("\\", with: "\\\\").replacing("'", with: "''") + "'"
    }
}
