public import Byte

extension PostgreSQL.Wire {
    public enum Frontend: Sendable, Hashable {
        case startup(version: Version, parameters: [Parameter])
        case sslRequest
        case gssEncryptionRequest
        case cancel(process: Int32, key: [Byte])

        case password(String)
        case saslInitial(mechanism: String, data: [Byte]?)
        case saslResponse([Byte])
        case gssResponse([Byte])

        case query(String)
        case parse(statement: String, query: String, kinds: [Kind])
        case bind(portal: String, statement: String, formats: [Format], values: [[Byte]?], results: [Format])
        case describe(Handle)
        case execute(portal: String, limit: Int32)
        case close(Handle)
        case sync
        case flush
        case functionCall(function: UInt32, formats: [Format], arguments: [[Byte]?], result: Format)
        case copyData([Byte])
        case copyDone
        case copyFail(String)
        case terminate
    }
}

extension PostgreSQL.Wire.Frontend {
    static let sslCode: Int32 = 80_877_103
    static let gssCode: Int32 = 80_877_104
    static let cancelCode: Int32 = 80_877_102

    public static func startup(
        user: String,
        database: String? = nil,
        parameters: [PostgreSQL.Wire.Parameter] = [],
        version: PostgreSQL.Wire.Version = .three
    ) -> Self {
        var all = [PostgreSQL.Wire.Parameter(name: "user", value: user)]
        if let database { all.append(PostgreSQL.Wire.Parameter(name: "database", value: database)) }
        return .startup(version: version, parameters: all + parameters)
    }
}
