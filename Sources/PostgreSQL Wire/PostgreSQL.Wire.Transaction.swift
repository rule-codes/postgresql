extension PostgreSQL.Wire {
    public enum Transaction: Sendable, Hashable {
        case idle
        case block
        case failed
    }
}

extension PostgreSQL.Wire.Transaction {
    public init?(status: UInt8) {
        switch status {
        case 0x49: self = .idle
        case 0x54: self = .block
        case 0x45: self = .failed
        default: return nil
        }
    }

    public var status: UInt8 {
        switch self {
        case .idle: 0x49
        case .block: 0x54
        case .failed: 0x45
        }
    }
}
