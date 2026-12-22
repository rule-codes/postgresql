#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import PostgreSQL_Migrations
    import PostgreSQL_SQL
    import Testing

    extension Allocations {
        @Test
        func `PostgreSQL Schemas Failure describes itself in one text`() {
            let failure = PostgreSQL.Schemas.Failure.path(found: "public", wanted: ["accounts", "billing"])
            Self.record("PostgreSQL.Schemas.Failure.description", expected: 1) {
                Benchmark.consume(failure.description)
            }
        }
    }
#endif
