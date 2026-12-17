public import PostgreSQL_SQL

extension PostgreSQL.Configuration {
    public struct TLS: Sendable, Hashable {
        public var mode: Mode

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

    public static func verified(rootCertificates: [Certificate]) -> Self {
        Self(mode: .verified, rootCertificates: rootCertificates)
    }
}
