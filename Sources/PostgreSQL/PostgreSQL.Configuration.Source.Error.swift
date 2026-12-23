public import PostgreSQL_SQL

extension PostgreSQL.Configuration.Source {
    public struct Error: Swift.Error, Hashable, Sendable, CustomStringConvertible {
        public let source: PostgreSQL.Configuration.Source

        public let reason: PostgreSQL.Configuration.Error

        public init(source: PostgreSQL.Configuration.Source, reason: PostgreSQL.Configuration.Error) {
            self.source = source
            self.reason = reason
        }
    }
}

extension PostgreSQL.Configuration.Source.Error {
    public var description: String {
        switch source {
        case .given: "the given address: \(reason)"
        case .variable(let name): "\(name): \(reason)"
        }
    }
}
