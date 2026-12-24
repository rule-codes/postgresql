public import ISO_9075_2
public import SQL

extension PostgreSQL.Search {
    public struct Vector: Sendable, Hashable {
        public let text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension PostgreSQL.Search.Vector: SQL.Query.Representable {}

extension PostgreSQL.Search.Vector: SQL.Query.Bindable {
    public var parameter: ISO.`9075`.`2`.Value { .text(text) }

    public var fragment: ISO.`9075`.`2`.Fragment { "CAST(\(parameter) AS TSVECTOR)" }
}

extension PostgreSQL.Search.Vector: SQL.Query.Decodable {
    public init(decoder: inout some SQL.Query.Decoder & ~Escapable) throws(SQL.Query.Decoding.Error) {
        self.init(try String(decoder: &decoder))
    }
}

extension PostgreSQL.Search.Vector: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("TSVECTOR", .text) }
}
