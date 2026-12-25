#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        package struct Hold: Sendable {
            private let arrival = AsyncStream.makeStream(of: Never.self)
            private let opening = AsyncStream.makeStream(of: Never.self)
            private let processing = AsyncStream.makeStream(of: Never.self)
        }
    }

    extension PostgreSQL.Proxy.Hold {
        package func arrived() async {
            for await _ in arrival.stream {}
        }

        package func release() async {
            opening.continuation.finish()
            for await _ in processing.stream {}
        }

        func pass() async {
            arrival.continuation.finish()
            for await _ in opening.stream {}
        }

        func processed() {
            processing.continuation.finish()
        }
    }
#endif
