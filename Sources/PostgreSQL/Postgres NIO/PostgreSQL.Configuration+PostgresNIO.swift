#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Cardinal
    internal import NIOCore
    internal import NIOSSL
    package import PostgresNIO

    extension PostgreSQL.Configuration {
        /// The engine's configuration for this one: over the Unix-domain socket ``socket`` names, unencrypted, or
        /// else over TCP. Reads the root certificate files, so it throws
        /// ``PostgreSQL/Error/Kind/tls`` for one that can't be read or holds no certificate.
        ///
        /// The pool runs no keep-alive query: the engine's has no time limit, so on a connection whose other end went
        /// silent it waits for ever, and the pool can then neither lend that connection nor close it (#37). A dead
        /// idle connection is closed by the idle timeout instead, or given up by the statement limit once lent.
        package func client() throws(PostgreSQL.Error) -> PostgresClient.Configuration {
            var configuration: PostgresClient.Configuration
            if let socket {
                configuration = PostgresClient.Configuration(
                    unixSocketPath: socket,
                    username: user,
                    password: password,
                    database: database
                )
            } else {
                try requireNamedHostForVerifiedTLS()
                configuration = PostgresClient.Configuration(
                    host: host,
                    port: port,
                    username: user,
                    password: password,
                    database: database,
                    tls: try tls.engine()
                )
                if tls.mode == .verified {
                    configuration.options.tlsServerName = host
                }
            }
            configuration.options.minimumConnections = 0
            configuration.options.maximumConnections = Int(clamping: poolSize)
            configuration.options.connectTimeout = timeout.connect
            configuration.options.connectionIdleTimeout = .seconds(60)
            configuration.options.keepAliveBehavior = nil
            let limit = timeout.statement + .seconds(1)
            let milliseconds = limit.components.seconds * 1_000 + limit.components.attoseconds / 1_000_000_000_000_000
            configuration.options.additionalStartupParameters = [("statement_timeout", "\(milliseconds)")]
            return configuration
        }
    }

    extension PostgreSQL.Configuration {
        /// The engine's configuration for one connection outside the pool: the probe that finds out why the pool
        /// can't connect.
        package func connection() throws(PostgreSQL.Error) -> PostgresConnection.Configuration {
            if let socket {
                var connection = PostgresConnection.Configuration(
                    unixSocketPath: socket,
                    username: user,
                    password: password,
                    database: database
                )
                connection.options.connectTimeout = TimeAmount(timeout.connect)
                return connection
            }
            try requireNamedHostForVerifiedTLS()
            let tls: PostgresConnection.Configuration.TLS
            if let configuration = try self.tls.configuration() {
                do {
                    tls = .require(try NIOSSLContext(configuration: configuration))
                } catch {
                    throw PostgreSQL.Error(kind: .tls, message: "\(error)")
                }
            } else {
                tls = .disable
            }
            var connection = PostgresConnection.Configuration(
                host: host,
                port: port,
                username: user,
                password: password,
                database: database,
                tls: tls
            )
            connection.options.connectTimeout = TimeAmount(timeout.connect)
            if self.tls.mode == .verified {
                connection.options.tlsServerName = host
            }
            return connection
        }
    }

    extension PostgreSQL.Configuration {
        /// ``TLS/Mode/verified`` checks the certificate against the host's name, and an address has none: the engine
        /// would then check no name at all. So an address with verified TLS is refused before anything connects.
        func requireNamedHostForVerifiedTLS() throws(PostgreSQL.Error) {
            guard tls.mode == .verified, isAddress(host) else { return }
            throw PostgreSQL.Error(
                kind: .tls,
                message: "verified TLS checks the server's certificate against a host name, and \(host) is an address: connect by the name the certificate is for"
            )
        }

        private func isAddress(_ host: String) -> Bool {
            if host.contains(":") { return true }
            let parts = host.split(separator: ".", omittingEmptySubsequences: false)
            return parts.count == 4 && parts.allSatisfy { part in UInt8(part) != nil }
        }
    }
#endif
