#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import PostgreSQL_Wire
    import Testing

    extension Allocations {
        @Test
        func `the messages hold what they were built from`() {
            Self.record("PostgreSQL.Wire.Frontend.startup(user:database:parameters:version:)", expected: 1) {
                Benchmark.consume(PostgreSQL.Wire.Frontend.startup(user: "a"))
            }
            Self.record("PostgreSQL.Wire.Startup.init(user:database:parameters:)", expected: 1) {
                Benchmark.consume(PostgreSQL.Wire.Startup(user: "a"))
            }
            let value = PostgreSQL.Wire.Value(kind: .text, format: .binary, bytes: nil)
            let values = [value]
            Self.record("PostgreSQL.Wire.Query.extended(_:values:results:)", expected: 5) {
                var query = PostgreSQL.Wire.Query()
                do throws(PostgreSQL.Wire.Query.Failure) {
                    Benchmark.consume(try query.extended("select 1", values: values))
                } catch {
                    Benchmark.consume(error)
                }
            }
        }

        @Test
        func `serializing into an empty buffer holds the buffer`() {
            let backend = PostgreSQL.Wire.Backend.parseComplete
            let frontend = PostgreSQL.Wire.Frontend.sync
            Self.record("PostgreSQL.Wire.Backend.serialize(_:into:)", expected: 1) {
                var buffer: [Byte] = []
                PostgreSQL.Wire.Backend.serialize(backend, into: &buffer)
                Benchmark.consume(buffer)
            }
            Self.record("PostgreSQL.Wire.Frontend.serialize(_:into:)", expected: 1) {
                var buffer: [Byte] = []
                PostgreSQL.Wire.Frontend.serialize(frontend, into: &buffer)
                Benchmark.consume(buffer)
            }
        }
    }
#endif
