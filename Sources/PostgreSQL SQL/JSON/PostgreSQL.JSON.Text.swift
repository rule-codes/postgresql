public import Byte
public import ISO_9075_2
public import SQL

extension PostgreSQL.JSON {
    public struct Text: Sendable, Hashable {
        public var bytes: [Byte]

        public init(_ bytes: [Byte]) {
            self.bytes = bytes
        }

        public init(_ text: String) {
            self.bytes = text.utf8.map(Byte.init(bitPattern:))
        }
    }
}

extension PostgreSQL.JSON.Text: CustomStringConvertible {
    public var description: String { String(decoding: bytes.map(\.underlying), as: UTF8.self) }
}

extension PostgreSQL.JSON.Text: SQL.Query.Representable {}

extension PostgreSQL.JSON.Text: SQL.Query.Bindable {
    public var parameter: ISO.`9075`.`2`.Value { .json(bytes) }
}

extension PostgreSQL.JSON.Text: SQL.Query.Decodable {
    public init(decoder: inout some SQL.Query.Decoder & ~Escapable) throws(SQL.Query.Decoding.Error) {
        guard let bytes = try decoder.decode([Byte].self) else { throw .missingRequiredColumn }
        self.init(bytes)
    }
}

extension PostgreSQL.JSON.Text: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("JSONB", .json) }
}

extension PostgreSQL.JSON.Text: PostgreSQL.JSON.Document {}
