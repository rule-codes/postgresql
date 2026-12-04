#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import NIOCore
    internal import NIOSSL
    package import PostgresNIO

    extension PostgreSQL.Configuration.TLS {
        package func engine() throws(PostgreSQL.Error) -> PostgresClient.Configuration.TLS {
            try configuration().map(PostgresClient.Configuration.TLS.require) ?? .disable
        }

        /// NIOSSL's configuration for this mode; `nil` when disabled.
        ///
        /// Closing waits at most a second for the server's answer to the TLS close, not NIOSSL's five: a connection
        /// given up after a statement outwaited its limit has a server that will not answer, and the statement's
        /// failure comes only once the connection is closed.
        func configuration() throws(PostgreSQL.Error) -> TLSConfiguration? {
            switch mode {
            case .disabled:
                return nil

            case .required:
                var configuration = TLSConfiguration.makeClientConfiguration()
                configuration.certificateVerification = .none
                configuration.shutdownTimeout = .seconds(1)
                return configuration

            case .verified:
                var configuration = TLSConfiguration.makeClientConfiguration()
                configuration.certificateVerification = .fullVerification
                configuration.shutdownTimeout = .seconds(1)
                if !rootCertificates.isEmpty {
                    var certificates: [NIOSSLCertificate] = []
                    for root in rootCertificates {
                        certificates += try root.certificates()
                    }
                    configuration.additionalTrustRoots = [.certificates(certificates)]
                }
                return configuration
            }
        }
    }
#endif
