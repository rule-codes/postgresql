public import Byte

extension PostgreSQL.Wire.Backend {
    public enum Authentication: Sendable, Hashable {
        case ok
        case cleartext
        case md5(salt: [Byte])
        case gss
        case gssContinue([Byte])
        case sspi
        case sasl([String])
        case saslContinue([Byte])
        case saslFinal([Byte])
    }
}

extension PostgreSQL.Wire.Backend.Authentication {
    public var code: Int32 {
        switch self {
        case .ok: 0
        case .cleartext: 3
        case .md5: 5
        case .gss: 7
        case .gssContinue: 8
        case .sspi: 9
        case .sasl: 10
        case .saslContinue: 11
        case .saslFinal: 12
        }
    }
}
