public import PostgreSQL_SQL

extension PostgreSQL.Configuration.TLS {
    /// One or more X.509 certificates in PEM form.
    public enum Certificate: Sendable, Hashable {
        /// PEM text: one or more `-----BEGIN CERTIFICATE-----` blocks.
        case pem(String)

        /// The path of a PEM file, read when the database is made.
        case file(String)
    }
}

#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import NIOSSL
    internal import PostgresNIO

    extension PostgreSQL.Configuration.TLS.Certificate {
        func certificates() throws(PostgreSQL.Error) -> [NIOSSLCertificate] {
            let certificates: [NIOSSLCertificate]
            do {
                switch self {
                case .pem(let text): certificates = try NIOSSLCertificate.fromPEMBytes(Array(text.utf8))
                case .file(let path): certificates = try NIOSSLCertificate.fromPEMFile(path)
                }
            } catch {
                throw PostgreSQL.Error(kind: .tls, message: "root certificate \(self) unreadable: \(error)")
            }
            guard !certificates.isEmpty else {
                throw PostgreSQL.Error(kind: .tls, message: "root certificate \(self) holds no certificate")
            }
            return certificates
        }
    }
#endif
