public import Byte

extension PostgreSQL.Wire.Query {
    public enum Event: Sendable, Hashable {
        case parsed
        case bound
        case closed
        case parameters([PostgreSQL.Wire.Kind])
        case columns([PostgreSQL.Wire.Column])
        case noData
        case row([[Byte]?])
        case complete(String)
        case empty
        case suspended
        case copyIn(format: PostgreSQL.Wire.Format, columns: [PostgreSQL.Wire.Format])
        case copyOut(format: PostgreSQL.Wire.Format, columns: [PostgreSQL.Wire.Format])
        case copyData([Byte])
        case copyDone
        case result([Byte]?)
        case failed([PostgreSQL.Wire.Field.Value])
        case notice([PostgreSQL.Wire.Field.Value])
        case notification(process: Int32, channel: String, payload: String)
        case parameter(PostgreSQL.Wire.Parameter)
        case ready(PostgreSQL.Wire.Transaction)
    }
}
