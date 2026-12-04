internal import ISO_9075_Foundation

extension PostgreSQL.Search {
    public struct Normalization: OptionSet, Sendable, Hashable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }
    }
}

extension PostgreSQL.Search.Normalization {
    /// Divides the rank by the document's length.
    public static let length = Self(rawValue: 2)

    /// Divides the rank by the mean harmonic distance between extents; `ts_rank_cd` only.
    public static let harmonicDistance = Self(rawValue: 4)

    /// Divides the rank by the number of unique words in the document.
    public static let unique = Self(rawValue: 8)

    /// Divides the rank by itself plus one.
    public static let unitRange = Self(rawValue: 32)

    /// The normalizations that divide by one plus the logarithm of a measure.
    public static var logarithmic: Logarithmic { Logarithmic() }

    @available(*, deprecated, renamed: "logarithmic.length")
    public static var logLength: Self { logarithmic.length }

    @available(*, deprecated, renamed: "unique")
    public static var uniqueWords: Self { unique }

    @available(*, deprecated, renamed: "logarithmic.unique")
    public static var logUniqueWords: Self { logarithmic.unique }

    var fragment: ISO.`9075`.Fragment { "\(raw: rawValue)" }
}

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
