#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Cardinal
    import ISO_9075
    import PostgreSQL_SQL
    import SQL
    import Testing

    extension Allocations {
        @Test
        func `PostgreSQL Function create builds its statement`() {
            let function = PostgreSQL.Function("a")
            Self.record("PostgreSQL.Function.create(_:body:)", expected: 10) {
                Benchmark.consume(function.create(body: "a"))
            }
        }

        @Test
        func `PostgreSQL Function drop builds its statement`() {
            let function = PostgreSQL.Function("a")
            Self.record("PostgreSQL.Function.drop(_:_:)", expected: 5) {
                Benchmark.consume(function.drop())
            }
        }

        @Test
        func `PostgreSQL JSONB queryBinding encodes its document`() {
            let document = PostgreSQL.JSONB<Int>(1)
            Self.record("PostgreSQL.JSONB.queryBinding", expected: 3) {
                Benchmark.consume(document.queryBinding)
            }
        }

        @Test
        func `PostgreSQL Notification Channel decode parses its JSON payload`() {
            let channel = PostgreSQL.Notification.Channel<Int>(json: "a")
            Self.record("PostgreSQL.Notification.Channel.decode(_:)", expected: 18) {
                Benchmark.consume(Result { () throws(ISO.`9075`.Error) in try channel.decode("a") })
            }
        }

        @Test
        func `PostgreSQL Notification Channel init keeps a decoder that holds its name`() {
            Self.record("PostgreSQL.Notification.Channel.init(json:)", expected: 2) {
                Benchmark.consume(PostgreSQL.Notification.Channel<Int>(json: "a"))
            }
        }

        @Test
        func `PostgreSQL Notification Channel listen builds its statement`() {
            let channel = PostgreSQL.Notification.Channel<Int>(json: "a")
            Self.record("PostgreSQL.Notification.Channel.listen()", expected: 2) {
                Benchmark.consume(channel.listen())
            }
        }

        @Test
        func `PostgreSQL Notification Channel notify builds its statement`() {
            let channel = PostgreSQL.Notification.Channel<Int>(json: "a")
            Self.record("PostgreSQL.Notification.Channel.notify(_:)", expected: 8) {
                Benchmark.consume(channel.notify(1))
            }
        }

        @Test
        func `PostgreSQL Notification Channel unlisten builds its statement`() {
            let channel = PostgreSQL.Notification.Channel<Int>(json: "a")
            Self.record("PostgreSQL.Notification.Channel.unlisten()", expected: 2) {
                Benchmark.consume(channel.unlisten())
            }
        }

        @Test
        func `PostgreSQL Search Query queryFragment builds its cast`() {
            let query = PostgreSQL.Search.Query("a")
            Self.record("PostgreSQL.Search.Query.queryFragment", expected: 3) {
                Benchmark.consume(query.queryFragment)
            }
        }

        @Test
        func `PostgreSQL Search Vector queryFragment builds its cast`() {
            let vector = PostgreSQL.Search.Vector("a")
            Self.record("PostgreSQL.Search.Vector.queryFragment", expected: 3) {
                Benchmark.consume(vector.queryFragment)
            }
        }

        @Test
        func `PostgreSQL Window ntile builds its call`() {
            let buckets: Cardinal = 1
            Self.record("PostgreSQL.Window.ntile(_:)", expected: 6) {
                Benchmark.consume(PostgreSQL.Window.ntile(buckets))
            }
        }
    }
#endif
