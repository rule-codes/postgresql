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

extension PostgreSQL.Search.Query: SQL.QueryRepresentable {}

extension PostgreSQL.Search.Query: SQL.QueryBindable {
    public var queryBinding: ISO.`9075`.Value { .text(text) }

    public var queryFragment: ISO.`9075`.Fragment { "CAST(\(queryBinding) AS TSQUERY)" }
}

extension PostgreSQL.Search.Query: SQL.QueryDecodable {
    public init(decoder: inout some SQL.QueryDecoder & ~Escapable) throws(SQL.QueryDecodingError) {
        self.init(try String(decoder: &decoder))
    }
}

extension PostgreSQL.Search.Query: PostgreSQL.Declarable {
    public static var declaration: PostgreSQL.Declaration { .init("TSQUERY", .text) }
}
