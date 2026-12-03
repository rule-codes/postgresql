internal import Byte
public import ISO_9075_Foundation
internal import RFC_4122
public import SQL
internal import Time

extension PostgreSQL {
    public struct Array<Element: SQL.QueryBindable & SQL.QueryDecodable> {
        public var elements: [Element.QueryOutput]

        public init(_ elements: [Element.QueryOutput]) {
            self.elements = elements
        }
    }
}

extension PostgreSQL.Array: Equatable where Element.QueryOutput: Equatable {}

extension PostgreSQL.Array: Hashable where Element.QueryOutput: Hashable {}

extension PostgreSQL.Array: Sendable where Element.QueryOutput: Sendable {}

extension PostgreSQL.Array: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: Element.QueryOutput...) {
        self.elements = elements
    }
}

extension PostgreSQL.Array: SQL.QueryRepresentable {
    public init(queryOutput: [Element.QueryOutput]) {
        self.elements = queryOutput
    }

    public var queryOutput: [Element.QueryOutput] { elements }
}

extension PostgreSQL.Array: SQL.QueryExpression, SQL.QueryBindable where Element: PostgreSQL.DataType {
    public var queryBinding: ISO.`9075`.Value {
        .array(elements.map { Element(queryOutput: $0).queryBinding }, of: Element.valueKind)
    }
}

extension PostgreSQL.Array: SQL.QueryDecodable {
    public init(decoder: inout some SQL.QueryDecoder & ~Escapable) throws(SQL.QueryDecodingError) {
        let text = try String(decoder: &decoder)
        self.elements = try Literal(text).fields.map { field throws(SQL.QueryDecodingError) in
            var element = Field.Decoder(field: field)
            return try Element(decoder: &element).queryOutput
        }
    }
}

extension PostgreSQL.Array {
    public static func empty() -> some SQL.QueryExpression<Self> where Element: PostgreSQL.DataType {
        SQL.Expression("ARRAY[]::\(raw: Element.typeName)[]", as: Self.self)
    }

    public static func of<Elements: Swift.Sequence>(_ elements: Elements) -> some SQL.QueryExpression<Self>
    where Elements.Element: SQL.QueryExpression, Elements.Element.QueryValue == Element {
        SQL.Expression("ARRAY[\(elements.map(\.queryFragment).joined(separator: ", "))]", as: Self.self)
    }
}

extension PostgreSQL.Array {
    enum Field: Equatable {
        case null
        case text(String)
    }

    struct Literal {
        let fields: [Field]

        init(_ text: String) throws(SQL.QueryDecodingError) {
            var characters = text[...]
            guard characters.popFirst() == "{", characters.popLast() == "}" else {
                throw .dataCorrupted("\(text) as a one-dimensional array")
            }
            var fields: [Field] = []
            while !characters.isEmpty {
                fields.append(try Self.field(&characters, in: text))
                switch characters.popFirst() {
                case ",", nil: continue
                case let separator?: throw .dataCorrupted("\(separator) after an element of \(text)")
                }
            }
            self.fields = fields
        }

        private static func field(_ characters: inout Substring, in text: String) throws(SQL.QueryDecodingError) -> Field {
            guard characters.first == "\"" else {
                let unquoted = characters.prefix { $0 != "," }
                characters.removeFirst(unquoted.count)
                guard !unquoted.contains("{") else { throw .dataCorrupted("\(text) as a one-dimensional array") }
                return unquoted.uppercased() == "NULL" ? .null : .text(String(unquoted))
            }
            characters.removeFirst()
            var value = ""
            while let character = characters.popFirst() {
                switch character {
                case "\"": return .text(value)
                case "\\":
                    guard let escaped = characters.popFirst() else { throw .dataCorrupted("\(text) ends inside an escape") }
                    value.append(escaped)
                default: value.append(character)
                }
            }
            throw .dataCorrupted("\(text) ends inside a quoted element")
        }
    }
}

extension PostgreSQL.Array.Field {
    struct Decoder: SQL.QueryDecoder {
        var field: PostgreSQL.Array<Element>.Field

        private func text() -> String? {
            switch field {
            case .null: nil
            case .text(let text): text
            }
        }

        private func parsed<Value>(
            _ parse: (String) -> Value?,
            as _: Value.Type
        ) throws(SQL.QueryDecodingError) -> Value? {
            guard let text = text() else { return nil }
            guard let value = parse(text) else { throw .typeMismatch(expected: "\(Value.self), found \(text)") }
            return value
        }

        mutating func decode(_ columnType: [Byte].Type) throws(SQL.QueryDecodingError) -> [Byte]? {
            guard let text = text() else { return nil }
            guard text.hasPrefix("\\x"), text.count % 2 == 0 else { throw .dataCorrupted("\(text) as bytea") }
            let digits = Swift.Array(text.utf8.dropFirst(2))
            return try stride(from: 0, to: digits.count, by: 2).map { offset throws(SQL.QueryDecodingError) in
                guard let value = UInt8(String(decoding: digits[offset..<offset + 2], as: UTF8.self), radix: 16) else {
                    throw .dataCorrupted("\(text) as bytea")
                }
                return Byte(value)
            }
        }

        mutating func decode(_ columnType: Double.Type) throws(SQL.QueryDecodingError) -> Double? {
            try parsed(Double.init, as: Double.self)
        }

        mutating func decode(_ columnType: Int64.Type) throws(SQL.QueryDecodingError) -> Int64? {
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

        mutating func decode(_ columnType: UInt64.Type) throws(SQL.QueryDecodingError) -> UInt64? {
            try parsed(UInt64.init, as: UInt64.self)
        }

        mutating func decode(_ columnType: String.Type) throws(SQL.QueryDecodingError) -> String? {
            text()
        }

        mutating func decode(_ columnType: Bool.Type) throws(SQL.QueryDecodingError) -> Bool? {
            try decode(Int64.self).map { $0 != 0 }
        }

        mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.QueryDecodingError) -> Time.Instant? {
            guard let text = text() else { return nil }
            do {
                return try ISO.`9075`.Literal.instant(text)
            } catch {
                throw .dataCorrupted("\(text) as a timestamp")
            }
        }

        mutating func decode(_ columnType: IETF.RFC.`4122`.UUID.Type) throws(SQL.QueryDecodingError) -> IETF.RFC.`4122`.UUID? {
            guard let text = text() else { return nil }
            do {
                return try IETF.RFC.`4122`.UUID(text)
            } catch {
                throw .dataCorrupted("\(text) as a UUID")
            }
        }
    }
}
