#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_9075_2
    import PostgreSQL_SQL
    import SQL
    import Testing

    extension Allocations {
        @Test
        func `PostgreSQL Function create builds its statement`() throws {
            let function = PostgreSQL.Function(try PostgreSQL.Identifier("a"))
            Self.record("PostgreSQL.Function.create(_:body:)", expected: 10) {
                Benchmark.consume(function.create(body: "a"))
            }
        }

        @Test
        func `PostgreSQL Function drop builds its statement`() throws {
            let function = PostgreSQL.Function(try PostgreSQL.Identifier("a"))
            Self.record("PostgreSQL.Function.drop(missing:_:)", expected: 5) {
                Benchmark.consume(function.drop())
            }
        }

        @Test
        func `PostgreSQL JSONB parameter encodes its document`() {
            let document = PostgreSQL.JSONB<Int>(1)
            Self.record("PostgreSQL.JSONB.parameter", expected: 3) {
                Benchmark.consume(document.parameter)
            }
        }

        @Test
        func `PostgreSQL Notification Channel decode parses its JSON payload`() throws {
            let channel = PostgreSQL.Notification.Channel<Int>(json: try PostgreSQL.Identifier("a"))
            Self.record("PostgreSQL.Notification.Channel.decode(_:)", expected: 18) {
                Benchmark.consume(Result { () throws(ISO.`9075`.`3`.Error) in try channel.decode("a") })
            }
        }

        @Test
        func `PostgreSQL Notification Channel init keeps a decoder that holds its name`() throws {
            let name = try PostgreSQL.Identifier("a")
            Self.record("PostgreSQL.Notification.Channel.init(json:)", expected: 2) {
                Benchmark.consume(PostgreSQL.Notification.Channel<Int>(json: name))
            }
        }

        @Test
        func `PostgreSQL Notification Channel notify builds its statement`() throws {
            let channel = PostgreSQL.Notification.Channel<Int>(json: try PostgreSQL.Identifier("a"))
            Self.record("PostgreSQL.Notification.Channel.notify(_:)", expected: 8) {
                Benchmark.consume(channel.notify(1))
            }
        }

        @Test
        func `PostgreSQL Search Query fragment builds its cast`() {
            let query = PostgreSQL.Search.Query("a")
            Self.record("PostgreSQL.Search.Query.fragment", expected: 3) {
                Benchmark.consume(query.fragment)
            }
        }

        @Test
        func `PostgreSQL Search Vector fragment builds its cast`() {
            let vector = PostgreSQL.Search.Vector("a")
            Self.record("PostgreSQL.Search.Vector.fragment", expected: 3) {
                Benchmark.consume(vector.fragment)
            }
        }
    }
#endif
