extension PostgreSQL {
    public struct Identifier: Sendable, Hashable {
        public let text: String

        public init(_ text: String) throws(Error) {
            guard !text.isEmpty else { throw .empty }
            guard text.utf8.count <= 63 else { throw .long(text) }
            guard !text.utf8.contains(0) else { throw .null(text) }
            self.text = text
        }

        private init(shortening text: String) {
            self.text = Self.shortened(text)
        }
    }
}

extension PostgreSQL.Identifier {
    init(fitting text: String) {
        do throws(Error) {
            try self.init(text)
        } catch {
            self.init(shortening: text)
        }
    }

    private static func shortened(_ text: String) -> String {
        var hash: UInt32 = 2_166_136_261
        for byte in text.utf8 {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }
        var bytes = text.utf8.filter { $0 != 0 }.prefix(54)
        while true {
            guard let kept = String(validating: bytes, as: UTF8.self) else {
                bytes = bytes.dropLast()
                continue
            }
            return kept + "_" + String(UInt64(hash) | 0x1_0000_0000, radix: 16).dropFirst()
        }
    }
}
