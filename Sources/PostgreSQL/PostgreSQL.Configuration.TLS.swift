public import PostgreSQL_SQL

#if Socket && !os(Windows)
    internal import TLS
#endif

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

#if Socket && !os(Windows)
    extension PostgreSQL.Configuration.TLS {
        func verification(store: TLS.Trust.Store = .system) throws(PostgreSQL.Error) -> TLS.Client.Verification {
            switch mode {
            case .disabled, .required: return .unverified

            case .verified:
                guard !rootCertificates.isEmpty else {
                    let trust: TLS.Trust?
                    do {
                        trust = try TLS.Trust.platform(store: store)
                    } catch {
                        throw PostgreSQL.Error(kind: .tls, message: "the platform's trusted roots are unreadable: \(error)")
                    }
                    guard let trust else { throw PostgreSQL.Error(kind: .tls, message: "the platform has no file of trusted roots") }
                    return .trusted(trust)
                }
                var text: [UInt8] = []
                for root in rootCertificates {
                    text += try root.pem()
                    text.append(0x0A)
                }
                let trust: TLS.Trust
                do {
                    trust = try TLS.Trust(pem: text)
                } catch {
                    throw PostgreSQL.Error(kind: .tls, message: "the root certificates are unreadable: \(error)")
                }
                guard !trust.anchors.isEmpty else { throw PostgreSQL.Error(kind: .tls, message: "the root certificates hold no certificate") }
                return .trusted(trust)
            }
        }
    }
#endif
