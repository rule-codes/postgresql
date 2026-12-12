public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public enum Error: Swift.Error, Hashable, Sendable, CustomStringConvertible {
        case missing(variable: String)

        case invalidPort(String)

        case invalidURL(Part, String)
    }
}

extension PostgreSQL.Configuration.Error {
    public var description: String {
        switch self {
        case .missing(let variable): Self.joined("no ", variable, " in the environment")
        case .invalidPort(let port): Self.joined("", port, " is not a port")
        case .invalidURL(let part, let found): Self.joined("the URL's ", part.rawValue, " is wrong: ", found)
        }
    }

    private static func joined(_ first: String, _ second: String, _ third: String, _ fourth: String = "") -> String {
        var text = ""
        text.reserveCapacity(first.utf8.count + second.utf8.count + third.utf8.count + fourth.utf8.count)
        text += first
        text += second
        text += third
        text += fourth
        return text
    }
}
