public import Byte

extension PostgreSQL.Wire.Startup {
    public enum Event: Sendable, Hashable {
        case password
        case sasl([String])
        case challenge([Byte])
        case outcome([Byte])
        case authenticated
        case parameter(PostgreSQL.Wire.Parameter)
        case key(process: Int32, key: [Byte])
        case negotiated(version: PostgreSQL.Wire.Version, unrecognized: [String])
        case notice([PostgreSQL.Wire.Field.Value])
        case ready(PostgreSQL.Wire.Transaction)
    }
}
