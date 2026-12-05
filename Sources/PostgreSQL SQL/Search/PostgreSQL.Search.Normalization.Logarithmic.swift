extension PostgreSQL.Search.Normalization {
    /// The normalizations that divide the rank by one plus the logarithm of a measure of the document.
    public struct Logarithmic: Sendable {}
}

extension PostgreSQL.Search.Normalization.Logarithmic {
    /// Divides the rank by one plus the logarithm of the document's length.
    public var length: PostgreSQL.Search.Normalization { .init(rawValue: 1) }

    /// Divides the rank by one plus the logarithm of the number of unique words in the document.
    public var unique: PostgreSQL.Search.Normalization { .init(rawValue: 16) }
}
