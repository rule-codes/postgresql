internal import ISO_9075_2

extension PostgreSQL.Search {
    public struct Configuration: Sendable, Hashable {
        public let name: String

        public init(_ name: String) {
            precondition(!name.isEmpty, "a text search configuration needs a name")
            self.name = name
        }
    }
}

extension PostgreSQL.Search.Configuration {
    var fragment: ISO.`9075`.`2`.Fragment {
        "\(text: name)::regconfig"
    }

    func vector(_ column: ISO.`9075`.`2`.Fragment) -> ISO.`9075`.`2`.Fragment {
        "to_tsvector(\(fragment), \(column))"
    }
}

extension PostgreSQL.Search.Configuration {
    public static var simple: Self { Self("simple") }

    public static var english: Self { Self("english") }

    public static var dutch: Self { Self("dutch") }

    public static var german: Self { Self("german") }

    public static var french: Self { Self("french") }

    public static var spanish: Self { Self("spanish") }
}
