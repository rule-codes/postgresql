internal import ISO_9075_2

extension PostgreSQL.Search {
    public struct Normalization: OptionSet, Sendable, Hashable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }
    }
}

extension PostgreSQL.Search.Normalization {
    public static let length = Self(rawValue: 2)

    public static let harmonicDistance = Self(rawValue: 4)

    public static let unique = Self(rawValue: 8)

    public static let unitRange = Self(rawValue: 32)

    public static var logarithmic: Logarithmic { Logarithmic() }

    var fragment: ISO.`9075`.`2`.Fragment { "\(raw: rawValue)" }
}
