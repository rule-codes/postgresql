internal import SQL

extension PostgreSQL.Array {
    struct Literal {
        let fields: [Field]

        init(_ text: String) throws(SQL.Query.Decoding.Error) {
            var bytes = text.utf8[...]
            guard bytes.popFirst() == 0x7B, bytes.popLast() == 0x7D else {
                throw .dataCorrupted("\(text) as a one-dimensional array")
            }
            var fields: [Field] = []
            while !bytes.isEmpty {
                fields.append(try Self.field(&bytes, in: text))
                switch bytes.popFirst() {
                case 0x2C, nil: continue
                default: throw .dataCorrupted("\(text) has no comma after an element")
                }
            }
            self.fields = fields
        }
    }
}

extension PostgreSQL.Array.Literal {
    private static func field(
        _ bytes: inout Substring.UTF8View,
        in text: String
    ) throws(SQL.Query.Decoding.Error) -> PostgreSQL.Array<Element>.Field {
        guard bytes.first == 0x22 else {
            let unquoted = bytes.prefix { $0 != 0x2C }
            bytes = bytes.drop { $0 != 0x2C }
            guard !unquoted.contains(0x7B) else { throw .dataCorrupted("\(text) as a one-dimensional array") }
            let value = String(Substring(unquoted))
            return value.uppercased() == "NULL" ? .null : .text(value)
        }
        _ = bytes.popFirst()
        var value = ""
        while true {
            let run = bytes.prefix { $0 != 0x22 && $0 != 0x5C }
            bytes = bytes.dropFirst(run.count)
            value.append(contentsOf: Substring(run))
            switch (bytes.popFirst(), bytes.first) {
            case (0x22, _):
                return .text(value)

            case (0x5C, 0x22):
                _ = bytes.popFirst()
                value.append("\"")

            case (0x5C, 0x5C):
                _ = bytes.popFirst()
                value.append("\\")

            case (0x5C, .some):
                continue

            default:
                throw .dataCorrupted("\(text) ends inside a quoted element")
            }
        }
    }
}
