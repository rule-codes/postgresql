extension PostgreSQL.Wire {
    public enum Format: Sendable, Hashable {
        case text
        case binary
    }
}

extension PostgreSQL.Wire.Format {
    public init?(code: Int16) {
        switch code {
        case 0: self = .text
        case 1: self = .binary
        default: return nil
        }
    }

    public var code: Int16 {
        switch self {
        case .text: 0
        case .binary: 1
        }
    }
}
