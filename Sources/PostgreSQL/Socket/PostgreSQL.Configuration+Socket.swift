#if Socket && !os(Windows)
    internal import File_System
    internal import IETF_RFC_3986
    internal import ISO_9075
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import TLS

    extension PostgreSQL.Configuration {
        var parameters: [PostgreSQL.Wire.Parameter] {
            let limit = timeout.statement + .seconds(1)
            let milliseconds = limit.components.seconds * 1_000 + limit.components.attoseconds / 1_000_000_000_000_000
            var parameters = [
                PostgreSQL.Wire.Parameter(name: "statement_timeout", value: "\(milliseconds)"),
                PostgreSQL.Wire.Parameter(name: "TimeZone", value: "UTC"),
            ]
            if !schemas.isEmpty {
                let searched = schemas.map(\.delimited).joined(separator: ",")
                parameters.append(PostgreSQL.Wire.Parameter(name: "search_path", value: searched))
            }
            return parameters
        }

        func requireNamedHostForVerifiedTLS() throws(PostgreSQL.Error) {
            guard tls.mode == .verified, case .network(let name) = host, name.registeredNameValue == nil else { return }
            throw PostgreSQL.Error(
                kind: .tls,
                message: "verified TLS checks the server's certificate against a host name, and \(host) is an address: connect by the name the certificate is for"
            )
        }
    }

    extension PostgreSQL.Configuration.TLS {
        func verification() throws(PostgreSQL.Error) -> TLS.Client.Verification {
            switch mode {
            case .disabled, .required: return .unverified

            case .verified:
                guard !rootCertificates.isEmpty else {
                    let platform: TLS.Trust?
                    do {
                        platform = try TLS.Trust.platform()
                    } catch {
                        throw PostgreSQL.Error(kind: .tls, message: "the platform's trusted roots are unreadable: \(error)")
                    }
                    guard let platform else { throw PostgreSQL.Error(kind: .tls, message: "the platform has no file of trusted roots") }
                    return .trusted(platform)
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

    extension PostgreSQL.Configuration.TLS.Certificate {
        func pem() throws(PostgreSQL.Error) -> [UInt8] {
            switch self {
            case .pem(let text): return Array(text.utf8)

            case .file(let path):
                guard let file = try? File.Path(path), let bytes = try? File(file).read.existing() else {
                    throw PostgreSQL.Error(kind: .tls, message: "root certificate \(self) unreadable")
                }
                return bytes.map { $0.underlying }
            }
        }
    }
#endif
