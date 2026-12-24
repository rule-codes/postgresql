#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_9075_2
    import PostgreSQL_SQL
    import SQL
    import Testing

    extension Allocations {
        @Test
        func `an aggregate, a search engine and a document hold their parts`() {
            Self.record("PostgreSQL.JSON.Text.init(_: String)", expected: 1) {
                Benchmark.consume(PostgreSQL.JSON.Text("1"))
            }
            Self.record("SQL.Query.Expression.json(quantifier:order:filter:)", expected: 6) {
                Benchmark.consume(true.json())
            }
            Self.record("SQL.Query.Expression.jsonb(quantifier:order:filter:)", expected: 6) {
                Benchmark.consume(true.jsonb())
            }
            Self.record("SQL.Search.Engine.postgresql(_:)", expected: 6) {
                Benchmark.consume(SQL.Search.Engine.postgresql(.english))
            }
        }
    }
#endif
