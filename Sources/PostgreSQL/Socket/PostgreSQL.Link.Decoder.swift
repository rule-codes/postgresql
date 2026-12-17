#if Socket && !PostgresNIO && !os(Windows)
    internal import Byte
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import Stream

    extension PostgreSQL.Link {
        struct Decoder: Stream.Decoder {
            var phase: PostgreSQL.Wire.Reader.Phase
        }
    }

    extension PostgreSQL.Link.Decoder {
        mutating func decode(_ input: Span<Byte>) throws(PostgreSQL.Wire.Error) -> sending Stream.Decoded<PostgreSQL.Wire.Backend> {
            guard !input.isEmpty else { return .more(consumed: 0) }
            let size: Int
            if case .encryption = phase, input[0].bitPattern != 0x45 {
                size = 1
            } else {
                guard input.count >= 5 else { return .more(consumed: 0) }
                var length = 0
                for offset in 1..<5 { length = length << 8 | Int(input[offset].bitPattern) }
                guard length >= 4, length <= PostgreSQL.Link.bytes else { throw .length(length) }
                size = 1 + length
            }
            guard input.count >= size else { return .more(consumed: 0) }
            var bytes: [Byte] = []
            bytes.reserveCapacity(size)
            for index in 0..<size { bytes.append(input[index]) }
            var reader = PostgreSQL.Wire.Reader(limit: PostgreSQL.Link.bytes, phase: phase)
            reader.append(bytes)
            guard let message = try reader.backend() else { return .more(consumed: 0) }
            phase = reader.phase
            return .message(message, consumed: size)
        }

        mutating func end(_ rest: Span<Byte>) throws(PostgreSQL.Wire.Error) -> sending PostgreSQL.Wire.Backend? {
            guard rest.isEmpty else { throw .malformed("a message that the end of the connection cut off") }
            return nil
        }
    }
#endif
