public import PostgreSQL_SQL

extension PostgreSQL.Error {
    /// What a ``PostgreSQL/Error`` is about.
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        /// The server ran the statement and refused it: a constraint, a syntax error, a serialization failure. The
        /// ``PostgreSQL/Error/code`` says which.
        case server

        /// No connection could be opened: the host is unknown, nothing listens on the port, or the server refuses
        /// connections.
        case connect

        /// The TLS handshake failed: the server offers no TLS, or its certificate is not trusted or not for its host.
        case tls

        /// The server refused the user or the password.
        case authentication

        /// A connection could not be opened, none came free, or the server did not answer a statement, in the
        /// configured time.
        case timeout

        /// The connection closed while it was in use: the server restarted, or the connection was terminated.
        case closed

        /// The task was cancelled.
        case cancelled

        /// A value could not be bound to a statement, or a row could not be decoded into the type asked for.
        case value
    }
}
