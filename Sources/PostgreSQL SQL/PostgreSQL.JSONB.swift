internal import Byte
public import ISO_9075
internal import JSON
internal import JSON_Standard_Library_Integration
public import SQL

extension PostgreSQL {
    @frozen public struct JSONB<Value: Codable> {
        public var document: Value

        public init(_ document: Value) {
            self.document = document
        }
    }
}

extension PostgreSQL.JSONB: Equatable where Value: Equatable {}

extension PostgreSQL.JSONB: Hashable where Value: Hashable {}

extension PostgreSQL.JSONB: Sendable where Value: Sendable {}

extension PostgreSQL.JSONB: SQL.Query.Representable {
    public init(queryOutput: Value) {
        self.init(queryOutput)
    }

    public var queryOutput: Value { document }
}

extension PostgreSQL.JSONB: SQL.Query.Bindable {
    public var queryBinding: ISO.`9075`.Value {
        do throws(EncodingError) {
            return .json(try JSON(encoding: document).serialize(keys: true ? .sorted : .preserved, as: [UInt8].self).map(Byte.init(bitPattern:)))
        } catch {
            return .invalid(ISO.`9075`.Value.Failure(error))
        }
    }
}

extension PostgreSQL.JSONB: SQL.Query.Decodable {
    public init(decoder: inout some SQL.Query.Decoder & ~Escapable) throws(SQL.Query.Decoding.Error) {
        try self.init(text: try String(decoder: &decoder))
    }
}

extension PostgreSQL.JSONB {
    init(text: String) throws(SQL.Query.Decoding.Error) {
        let parsed: JSON
        do throws(JSON.Error) {
            parsed = try JSON.parse(text)
        } catch {
            throw .dataCorrupted("\(text) as JSONB \(Value.self)")
        }
        do throws(DecodingError) {
            self.init(try parsed.decode(Value.self))
        } catch {
            throw .dataCorrupted("\(text) as JSONB \(Value.self)")
        }
    }

    var textBinding: ISO.`9075`.Value {
        do throws(EncodingError) {
            return .text(try JSON(encoding: document).serialize(keys: true ? .sorted : .preserved))
        } catch {
            return .invalid(ISO.`9075`.Value.Failure(error))
        }
    }
}
