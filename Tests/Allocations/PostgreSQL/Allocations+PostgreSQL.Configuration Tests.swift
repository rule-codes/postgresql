#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import IETF_RFC_3986
    import PostgreSQL
    import PostgreSQL_SQL
    import Testing

    extension Allocations {
        @Test
        func `PostgreSQL Configuration reads a URI`() throws {
            let uri = try IETF.RFC.`3986`.URI("postgres://a@localhost/a")
            Self.record("PostgreSQL.Configuration.init(_:defaultMode:)", expected: 0) {
                do throws(PostgreSQL.Configuration.Error) {
                    Benchmark.consume(try PostgreSQL.Configuration(uri))
                } catch {
                    Benchmark.consume(error)
                }
            }
        }
    }
#endif
