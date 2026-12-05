public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    /// How long the steps of a read or write may take before they fail with ``PostgreSQL/Error/Kind/timeout``.
    public struct Timeout: Sendable, Hashable {
        /// How long opening a connection may take.
        public var connect: Duration

        /// How long a read or write waits for a free connection.
        public var acquire: Duration

        /// How long one statement may wait for the server's answer. A statement that waits longer fails and its
        /// connection is closed, so the pool opens a new one in its place: a connection whose other end went silent is
        /// given up instead of waited on for ever. The server gives the statement up a second later, so that it does
        /// not run on and hold a connection of the server's.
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
