extension PostgreSQL.Wire {
    public enum Error: Swift.Error, Sendable, Hashable {
        case length(Int)
        case type(UInt8)
        case malformed(String)
        case unexpected(String)
    }
}

extension PostgreSQL.Wire.Error: CustomStringConvertible {
    public var description: String {
        switch self {
        case .length(let length): "a length of \(length)"
        case .type(let type): "the type \(type)"
        case .malformed(let text), .unexpected(let text): text
        }
    }
}
