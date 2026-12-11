public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public struct Timeout: Sendable, Hashable {
        public var connect: Duration

        public var acquire: Duration

        public var statement: Duration

        public init(
            connect: Duration = .seconds(10),
            acquire: Duration = .seconds(30),
            statement: Duration = .seconds(30)
        ) {
            self.connect = connect
            self.acquire = acquire
            self.statement = statement
        }
    }
}
