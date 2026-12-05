public import ISO_9075_Foundation
public import SQL

extension PostgreSQL.Search {
    public struct Query: Sendable, Hashable {
        public let text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension PostgreSQL.Search.Query: SQL.Query.Representable {}

extension PostgreSQL.Search.Query: SQL.Query.Bindable {
    public var queryBinding: ISO.`9075`.Value { .text(text) }

    public var queryFragment: ISO.`9075`.Fragment { "CAST(\(queryBinding) AS TSQUERY)" }
}

extension PostgreSQL.Search.Query: SQL.Query.Decodable {
    public init(decoder: inout some SQL.Query.Decoder & ~Escapable) throws(SQL.Query.Decoding.Error) {
        self.init(try String(decoder: &decoder))
    }
}

extension PostgreSQL.Search.Query: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("TSQUERY", .text) }
}
