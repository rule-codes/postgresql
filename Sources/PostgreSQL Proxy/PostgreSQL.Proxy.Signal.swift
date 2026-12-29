#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        struct Signal: Sendable {
            private let stream = AsyncStream.makeStream(of: Never.self)
        }
    }

    extension PostgreSQL.Proxy.Signal {
        func give() {
            stream.continuation.finish()
        }

        func given() async {
            var iterator = stream.stream.makeAsyncIterator()
            _ = await iterator.next()
        }
    }
#endif
