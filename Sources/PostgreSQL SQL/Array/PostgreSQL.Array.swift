internal import Byte
public import Cardinal
internal import IETF_RFC_4122
public import ISO_9075
public import SQL
internal import Time

extension PostgreSQL {
    public struct Array<Element: SQL.Query.Bindable & SQL.Query.Decodable> {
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

extension PostgreSQL.Array: SQL.Query.Representable {
    public init(queryOutput: [Element.QueryOutput]) {
        self.elements = queryOutput
    }

    public var queryOutput: [Element.QueryOutput] { elements }
}

extension PostgreSQL.Array: SQL.Query.Expression, SQL.Query.Bindable where Element: PostgreSQL.Declarable {
    public var queryBinding: ISO.`9075`.Value {
        .array(elements.map { Element(queryOutput: $0).queryBinding }, of: Element.declaration.kind)
    }
}

extension PostgreSQL.Array: SQL.Query.Decodable {
    public init(decoder: inout some SQL.Query.Decoder & ~Escapable) throws(SQL.Query.Decoding.Error) {
        guard let value = try decoder.decode(ISO.`9075`.Value.self) else { throw .missingRequiredColumn }
        let fields: [Field]
        switch value {
        case .array(let values, _):
            guard !values.contains(where: \.isArray) else { throw .dataCorrupted("\(value) as a one-dimensional array") }
            fields = values.map(Field.init(value:))

        case .text(let text):
            fields = try Literal(text).fields

        default:
            throw .typeMismatch(expected: "an array, found \(value)")
        }
        self.elements = try fields.map { field throws(SQL.Query.Decoding.Error) in
            var element = Field.Decoder(field: field)
            return try Element(decoder: &element).queryOutput
        }
    }
}

extension PostgreSQL.Array {
    public static func empty() -> some SQL.Query.Expression<Self> where Element: PostgreSQL.Declarable {
        SQL.Expression("ARRAY[]::\(raw: Element.declaration.name)[]", as: Self.self)
    }

    public static func of<Elements: Swift.Sequence>(_ elements: Elements) -> some SQL.Query.Expression<Self>
    where Elements.Element: SQL.Query.Expression, Elements.Element.QueryValue == Element {
        SQL.Expression("ARRAY[\(elements.map(\.queryFragment).joined(separator: ", "))]", as: Self.self)
    }
}

extension PostgreSQL.Array {
    public static func fill(_ value: some SQL.Query.Expression<Element>, count: Cardinal) -> some SQL.Query.Expression<Self> {
        SQL.Expression("array_fill(\(value), ARRAY[\(raw: count.description)])", as: Self.self)
    }
}

extension ISO.`9075`.Value {
    fileprivate var isArray: Bool {
        if case .array = self { true } else { false }
    }
}
