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

        @Test
        func `PostgreSQL Configuration reads the first address`() {
            let addresses: [Swift.String?] = [nil, "postgres://a@localhost/a"]
            // CEILING: the URI the address is parsed into keeps a cache object and the array of its path segments.
            Self.record("PostgreSQL.Configuration.first(of:defaultMode:)", expected: 2) {
                do throws(PostgreSQL.Configuration.Error) {
                    Benchmark.consume(try PostgreSQL.Configuration.first(of: addresses))
                } catch {
                    Benchmark.consume(error)
                }
            }
        }

        @Test
        func `PostgreSQL Configuration reads a given address`() {
            let address: Swift.String? = "postgres://a@localhost/a"
            // CEILING: the URI the address is parsed into keeps a cache object and the array of its path segments.
            Self.record("PostgreSQL.Configuration.init(given:variables:environment:)", expected: 2) {
                do throws(PostgreSQL.Configuration.Source.Error) {
                    Benchmark.consume(try PostgreSQL.Configuration(given: address, variables: []))
                } catch {
                    Benchmark.consume(error)
                }
            }
        }
    }
#endif
