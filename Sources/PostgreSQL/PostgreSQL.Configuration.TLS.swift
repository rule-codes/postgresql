public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    /// Whether a connection is encrypted, and what it checks of the server it reaches.
    public struct TLS: Sendable, Hashable {
        public var mode: Mode

        /// Certificates trusted as roots besides the system's, for a server whose certificate a private authority
        /// signed. Only ``Mode/verified`` reads them.
        public var rootCertificates: [Certificate]

        public init(mode: Mode, rootCertificates: [Certificate] = []) {
            self.mode = mode
            self.rootCertificates = rootCertificates
        }
    }
}

extension PostgreSQL.Configuration.TLS {
    public static let disabled = Self(mode: .disabled)

    public static let required = Self(mode: .required)

    public static let verified = Self(mode: .verified)

    /// Verified against the system's roots and `rootCertificates`.
    public static func verified(rootCertificates: [Certificate]) -> Self {
        Self(mode: .verified, rootCertificates: rootCertificates)
    }
}

#if PostgresNIO && !os(Windows)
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
