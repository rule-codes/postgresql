#if Socket && !os(Windows)
    internal import Byte
    internal import Cardinal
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
            var reader = PostgreSQL.Wire.Reader(limit: PostgreSQL.Link.limit, phase: phase)
            if let size = try reader.size(of: input).map({ Int(bitPattern: $0) }), input.count >= size {
                var bytes: [Byte] = []
                bytes.reserveCapacity(size)
                var index = 0
                while index < size {
                    bytes.append(input[index])
                    index += 1
                }
                reader.append(bytes)
                if let message = try reader.backend() {
                    phase = reader.phase
                    return .message(message, consumed: size)
                }
            }
            return .more(consumed: 0)
        }

        mutating func end(_ rest: Span<Byte>) throws(PostgreSQL.Wire.Error) -> sending PostgreSQL.Wire.Backend? {
            guard rest.isEmpty else { throw .malformed("a message that the end of the connection cut off") }
            return nil
        }
    }
#endif
