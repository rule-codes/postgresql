public import Byte
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue == [Byte] {
    public func encode(_ encoding: PostgreSQL.Binary.Encoding) -> some SQL.Query.Expression<String> {
        SQL.Expression("encode(\(self), \(text: encoding.rawValue))", as: String.self)
    }
}

extension SQL.Query.Expression where QueryValue == String {
    public func decode(_ encoding: PostgreSQL.Binary.Encoding) -> some SQL.Query.Expression<[Byte]> {
        SQL.Expression("decode(\(self), \(text: encoding.rawValue))", as: [Byte].self)
    }
}
