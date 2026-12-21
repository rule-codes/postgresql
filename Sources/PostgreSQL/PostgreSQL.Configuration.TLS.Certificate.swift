public import PostgreSQL_SQL

#if Socket && !os(Windows)
    internal import Byte
    internal import File_System
#endif

extension PostgreSQL.Configuration.TLS {
    public enum Certificate: Sendable, Hashable {
        case pem(String)

        case file(String)
    }
}

#if Socket && !os(Windows)
    extension PostgreSQL.Configuration.TLS.Certificate {
        func pem() throws(PostgreSQL.Error) -> [UInt8] {
            switch self {
            case .pem(let text): return Array(text.utf8)

            case .file(let path):
                let bytes: [Byte]?
                do {
                    bytes = try File(File.Path(path)).read.existing()
                } catch {
                    throw PostgreSQL.Error(kind: .tls, message: "root certificate \(self) unreadable: \(error)")
                }
                guard let bytes else { throw PostgreSQL.Error(kind: .tls, message: "root certificate \(self) unreadable") }
                return bytes.map { $0.underlying }
            }
        }
    }
#endif
