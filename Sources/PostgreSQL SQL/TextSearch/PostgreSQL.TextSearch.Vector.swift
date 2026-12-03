public import ISO_9075_Foundation
public import SQL

extension PostgreSQL.TextSearch {
    public struct Vector: Sendable, Hashable {
        public let text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension PostgreSQL.TextSearch.Vector: SQL.QueryRepresentable {}

extension PostgreSQL.TextSearch.Vector: SQL.QueryBindable {
    public var queryBinding: ISO.`9075`.Value { .text(text) }

    public var queryFragment: ISO.`9075`.Fragment { "CAST(\(queryBinding) AS TSVECTOR)" }
}

extension PostgreSQL.TextSearch.Vector: SQL.QueryDecodable {
    public init(decoder: inout some SQL.QueryDecoder & ~Escapable) throws(SQL.QueryDecodingError) {
        self.init(try String(decoder: &decoder))
    }
}

extension PostgreSQL.TextSearch.Vector: PostgreSQL.DataType {
    public static var typeName: String { "TSVECTOR" }

    public static var valueKind: ISO.`9075`.Value.Kind { .text }
}
