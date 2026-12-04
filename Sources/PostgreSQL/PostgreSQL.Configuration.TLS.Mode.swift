public import PostgreSQL_SQL

extension PostgreSQL.Configuration.TLS {
    /// How much of the server's identity the connection checks.
    public enum Mode: Sendable, Hashable {
        /// No encryption. A server that requires TLS refuses the connection.
        case disabled

        /// Encrypted, but the server's certificate is not checked: protects against reading, not against a server
        /// that impersonates the real one. `sslmode=require` in a URL.
        case required

        /// Encrypted, with the server's certificate chain checked against the trusted roots and its name against
        /// ``PostgreSQL/Configuration/host``. `sslmode=verify-full` in a URL.
        case verified
    }
}
