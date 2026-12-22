internal import SQL

extension PostgreSQL.Array {
    struct Literal {
        let fields: [Field]

        init(_ text: String) throws(SQL.Query.Decoding.Error) {
            var characters = Substring(text)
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
    }
}

extension PostgreSQL.Array.Literal {
    private static func field(
        _ characters: inout Substring,
        in text: String
    ) throws(SQL.Query.Decoding.Error) -> PostgreSQL.Array<Element>.Field {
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
            case "\"":
                return .text(value)

            case "\\":
                guard let escaped = characters.popFirst() else { throw .dataCorrupted("\(text) ends inside an escape") }
                value.append(escaped)

            default:
                value.append(character)
            }
        }
        throw .dataCorrupted("\(text) ends inside a quoted element")
    }
}
