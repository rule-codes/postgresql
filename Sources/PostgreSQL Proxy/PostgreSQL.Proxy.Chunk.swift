#if Socket && !os(Windows)
    internal import Byte
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Stream

    extension PostgreSQL.Proxy {
        struct Chunk {}
    }

    extension PostgreSQL.Proxy.Chunk: Stream.Decoder {
        func decode(_ input: Span<Byte>) throws(Never) -> sending Stream.Decoded<[Byte]> {
            guard !input.isEmpty else { return .more(consumed: 0) }
            var bytes: [Byte] = []
            bytes.reserveCapacity(input.count)
            for index in input.indices { bytes.append(input[index]) }
            return .message(bytes, consumed: input.count)
        }

        func end(_ rest: Span<Byte>) throws(Never) -> sending [Byte]? { nil }
    }
#endif
