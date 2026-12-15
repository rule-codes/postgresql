extension PostgreSQL.Wire.Startup {
    public enum State: Sendable, Hashable {
        case authenticating
        case password
        case sasl
        case challenge
        case waiting
        case outcome
        case authenticated
        case ready
        case failed
    }
}
