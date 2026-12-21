import Binary
import Byte
import PostgreSQL_Wire
import Testing

extension Capture {
    enum Message: Equatable {
        case frontend(PostgreSQL.Wire.Frontend)
        case backend(PostgreSQL.Wire.Backend)
    }
}

extension Capture {
    func bytes(_ direction: Direction) -> [Byte] {
        chunks.filter { $0.0 == direction }.flatMap { Self.bytes(hex: $0.1) }
    }

    func messages() throws(PostgreSQL.Wire.Error) -> [Message] {
        var frontend = PostgreSQL.Wire.Reader(limit: 1_048_576)
        var backend = PostgreSQL.Wire.Reader(limit: 1_048_576)
        var messages: [Message] = []
        for (direction, hex) in chunks {
            switch direction {
            case .frontend:
                frontend.append(Self.bytes(hex: hex))
                while let message = try frontend.frontend() {
                    backend.observe(message)
                    messages.append(.frontend(message))
                }
                #expect(frontend.buffered == 0)

            case .backend:
                backend.append(Self.bytes(hex: hex))
                while let message = try backend.backend() {
                    frontend.observe(message)
                    messages.append(.backend(message))
                }
                #expect(backend.buffered == 0)
            }
        }
        return messages
    }

    static func bytes(hex: String) -> [Byte] {
        var bytes: [Byte] = []
        var high: UInt8?
        for unit in hex.utf8 {
            let nibble = unit <= 0x39 ? unit - 0x30 : unit - 0x57
            if let first = high {
                bytes.append(Byte(bitPattern: first << 4 | nibble))
                high = nil
            } else {
                high = nibble
            }
        }
        return bytes
    }
}

extension [Capture.Message] {
    var frontend: [PostgreSQL.Wire.Frontend] {
        compactMap { if case .frontend(let message) = $0 { message } else { nil } }
    }

    var backend: [PostgreSQL.Wire.Backend] {
        compactMap { if case .backend(let message) = $0 { message } else { nil } }
    }
}

extension Swift.Sequence where Element: Binary.Serializable {
    var serialized: [Byte] {
        var bytes: [Byte] = []
        for message in self { bytes.append(message) }
        return bytes
    }
}
