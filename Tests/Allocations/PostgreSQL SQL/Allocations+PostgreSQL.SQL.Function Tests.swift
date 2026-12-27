#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_9075_2
    import PostgreSQL_SQL
    import SQL
    import Testing

    extension Allocations {
        @Test
        func `functions of any number of values gather them once`() {
            Self.record("PostgreSQL.Text.concatenate(separator:_:_:)", expected: 12) {
                Benchmark.consume(PostgreSQL.Text.concatenate(separator: "a", "b", "c"))
            }
            Self.record("PostgreSQL.Text.format(_:_:)", expected: 12) {
                Benchmark.consume(PostgreSQL.Text.format("a", "b", "c"))
            }
            Self.record("PostgreSQL.JSON.buildArray(_:format:)", expected: 11) {
                Benchmark.consume(PostgreSQL.JSON.buildArray(1, 2))
            }
            Self.record("PostgreSQL.JSON.object(_:format:)", expected: 16) {
                Benchmark.consume(PostgreSQL.JSON.object(("a", 1), ("b", 2)))
            }
            Self.record("PostgreSQL.Comparison.count(nulls:)", expected: 10) {
                Benchmark.consume(PostgreSQL.Comparison.count(nulls: 1, 2))
            }
            Self.record("PostgreSQL.Comparison.count(values:)", expected: 10) {
                Benchmark.consume(PostgreSQL.Comparison.count(values: 1, 2))
            }
        }

        @Test
        func `functions of an expression hold their arguments`() {
            Self.record("SQL.Query.Expression.percentile(continuous:filter:)", expected: 5) {
                Benchmark.consume(1.5.percentile(continuous: 0.5))
            }
            Self.record("SQL.Query.Expression.percentile(discrete:filter:)", expected: 5) {
                Benchmark.consume(1.5.percentile(discrete: 0.5))
            }
            Self.record("SQL.Query.Expression.bucket(from:to:of:)", expected: 7) {
                Benchmark.consume(1.5.bucket(from: 1.0, to: 2.0, of: 3))
            }
            Self.record("SQL.Query.Expression.regexpCount(_:start:flags:)", expected: 15) {
                Benchmark.consume("a".regexpCount("b", start: 2))
            }
        }
    }
#endif
