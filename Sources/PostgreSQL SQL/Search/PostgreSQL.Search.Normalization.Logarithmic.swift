extension PostgreSQL.Search.Normalization {
    public struct Logarithmic: Sendable {}
}

extension PostgreSQL.Search.Normalization.Logarithmic {
    public var length: PostgreSQL.Search.Normalization { .init(rawValue: 1) }

    public var unique: PostgreSQL.Search.Normalization { .init(rawValue: 16) }
}
