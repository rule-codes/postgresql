#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        package struct Hold: Sendable {
            private let arrival = Signal()
            private let opening = Signal()
            private let processing = Signal()
        }
    }

    extension PostgreSQL.Proxy.Hold {
        package func arrived() async {
            await arrival.given()
        }

        package func release() async {
            opening.give()
            await processing.given()
        }

        func pass() async {
            arrival.give()
            await opening.given()
        }

        func processed() {
            processing.give()
        }
    }
#endif
