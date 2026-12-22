#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_9075
    import ISO_9075_Call_Level_Interface
    import PostgreSQL
    import PostgreSQL_SQL
    import Testing

    extension Allocations {
        @Test
        func `ISO 9075 Error init from an error without a code keeps its description`() {
            let error = PostgreSQL.Error(kind: .server, message: "a")
            Self.record("ISO.`9075`.Error.init(_:)", expected: 1) {
                Benchmark.consume(ISO.`9075`.Error(error))
            }
        }

        @Test
        func `PostgreSQL Configuration init from a complete environment makes no allocation`() {
            let environment = [
                "DATABASE_HOST": "localhost",
                "DATABASE_PORT": "5432",
                "DATABASE_USER": "user",
                "DATABASE_NAME": "database",
            ]
            Self.record("PostgreSQL.Configuration.init(environment:)", expected: 0) {
                Benchmark.consume(Result { () throws(PostgreSQL.Configuration.Error) in try PostgreSQL.Configuration(environment: environment) })
            }
        }
    }
#endif
