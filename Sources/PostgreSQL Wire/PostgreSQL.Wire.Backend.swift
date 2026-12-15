public import Byte

extension PostgreSQL.Wire {
    public enum Backend: Sendable, Hashable {
        case ssl(accepted: Bool)
        case gss(accepted: Bool)
        case authentication(Authentication)
        case key(process: Int32, key: [Byte])
        case bindComplete
        case closeComplete
        case commandComplete(String)
        case copyIn(format: Format, columns: [Format])
        case copyOut(format: Format, columns: [Format])
        case copyBoth(format: Format, columns: [Format])
        case copyData([Byte])
        case copyDone
        case row([[Byte]?])
        case emptyQuery
        case error([Field.Value])
        case functionResult([Byte]?)
        case negotiate(version: Version, unrecognized: [String])
        case noData
        case notice([Field.Value])
        case notification(process: Int32, channel: String, payload: String)
        case parameters([Kind])
        case parameter(Parameter)
        case parseComplete
        case portalSuspended
        case ready(Transaction)
        case columns([Column])
    }
}
