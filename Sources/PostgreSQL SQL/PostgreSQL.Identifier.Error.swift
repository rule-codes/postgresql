extension PostgreSQL.Identifier {
    public enum Error: Swift.Error, Hashable, Sendable, CustomStringConvertible {
        case empty

        case long(String)

        case null(String)
    }
}

extension PostgreSQL.Identifier.Error {
    public var description: String {
        switch self {
        case .empty: "a name in PostgreSQL has at least one byte"
        case .long(let name): "PostgreSQL keeps 63 bytes of a name, and this one is longer: \(name)"
        case .null(let name): "a name in PostgreSQL cannot hold the character U+0000: \(name)"
        }
    }
}
