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
        case .missing(let variable): "no \(variable) in the environment"
        case .invalidPort(let port): "\(port) is not a port"
        case .invalidURL(let part, let found): "the URL's \(part) is wrong: \(found)"
        }
    }
}
