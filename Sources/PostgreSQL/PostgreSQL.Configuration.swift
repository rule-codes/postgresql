public import PostgreSQL_SQL

extension PostgreSQL {
    /// Where a ``PostgreSQL/Database`` connects, as whom, how securely, and how many connections it keeps.
    ///
    /// Made directly, from a `postgres://` URL with ``init(url:)``, or from the process environment with
    /// ``init(environment:)``.
    public struct Configuration: Sendable, Hashable {
        /// The server's host name or address, or, when it starts with `/`, the directory that holds the server's
        /// Unix-domain socket, as libpq reads `host`: `/var/run/postgresql`, `/tmp`. See ``socket``.
        public var host: String

        /// The server's port. 5432 by default. A server names its Unix-domain socket after its port too.
        public var port: Int

        /// The role to connect as.
        public var user: String

        /// The role's password, when the server asks for one.
        public var password: String?

        /// The database to connect to.
        public var database: String

        /// Whether, and how strictly, the connection is encrypted. ``TLS/disabled`` by default. A connection over a
        /// Unix-domain socket never leaves the machine and is not encrypted, whatever this says, as with libpq.
        public var tls: TLS

        /// The most connections the database holds open at once. Work beyond that many waits for one to come free.
        public var poolSize: Int

        /// How long opening a connection may take before it fails with ``PostgreSQL/Error/Kind/timeout``.
        public var connectTimeout: Duration

        /// How long a read or write waits for a free connection before it fails with
        /// ``PostgreSQL/Error/Kind/timeout``.
        public var acquireTimeout: Duration

        /// How long one statement may wait for the server's answer. A statement that waits longer fails with
        /// ``PostgreSQL/Error/Kind/timeout`` and its connection is closed, so the pool opens a new one in its place: a
        /// connection whose other end went silent is given up instead of waited on for ever. The server gives the
        /// statement up a second later, so that it does not run on and hold a connection of the server's.
        public var statementTimeout: Duration

        public init(
            host: String,
            port: Int = 5432,
            user: String,
            password: String? = nil,
            database: String,
            tls: TLS = .disabled,
            poolSize: Int = 10,
            connectTimeout: Duration = .seconds(10),
            acquireTimeout: Duration = .seconds(30),
            statementTimeout: Duration = .seconds(30)
        ) {
            self.host = host
            self.port = port
            self.user = user
            self.password = password
            self.database = database
            self.tls = tls
            self.poolSize = poolSize
            self.connectTimeout = connectTimeout
            self.acquireTimeout = acquireTimeout
            self.statementTimeout = statementTimeout
        }
    }
}

extension PostgreSQL.Configuration {
    /// The path of the server's Unix-domain socket, when ``host`` names a directory: the file `.s.PGSQL.` and the
    /// ``port`` in that directory, where a PostgreSQL server puts it. `nil` for a host reached over TCP.
    ///
    /// A server on the same machine is usually reached this way, and it can then tell which account connects, so
    /// its `peer` and `trust` rules for local connections ask for no password.
    public var socket: String? {
        guard host.hasPrefix("/") else { return nil }
        return "\(host)\(host.hasSuffix("/") ? "" : "/").s.PGSQL.\(port)"
    }

    /// The directory a server puts its Unix-domain socket in when nothing says otherwise: `/var/run/postgresql` on
    /// Linux, where the distributions' packages and the official container image put it, and PostgreSQL's own
    /// default `/tmp` elsewhere.
    public static var defaultSocketDirectory: String {
        #if os(Linux) || os(Android)
            "/var/run/postgresql"
        #else
            "/tmp"
        #endif
    }
}
