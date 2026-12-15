extension PostgreSQL.Wire.Query {
    public enum State: Sendable, Hashable {
        case ready
        case running
        case copyIn
        case copyOut
        case failed
    }
}
