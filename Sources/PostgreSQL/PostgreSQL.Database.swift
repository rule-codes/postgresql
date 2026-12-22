#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import SQL
    public import ISO_9075_Call_Level_Interface
    internal import Synchronization

    extension PostgreSQL {
        public struct Database: ISO.`9075`.Database, Sendable {
            package let engine: Engine

            public init<Timer: Clock<Duration>>(
                configuration: PostgreSQL.Configuration,
                clock: Timer = ContinuousClock(),
                observer: (@Sendable (SQL.Observation) -> Void)? = nil
            ) throws(PostgreSQL.Error) {
                if configuration.socket == nil {
                    try configuration.requireNamedHostForVerifiedTLS()
                    if configuration.tls.mode == .verified, !configuration.tls.rootCertificates.isEmpty {
                        _ = try configuration.tls.verification()
                    }
                }
                self.engine = try Engine(configuration: configuration, clock: clock, observer: observer)
            }
        }
    }

    extension PostgreSQL.Database: SQL.Observation.Database {
        public func observe(statements observer: @escaping @Sendable (SQL.Observation) -> Void) -> SQL.Observation.Subscription {
            engine.observers.observe(observer)
        }
    }

    extension PostgreSQL.Database {
        public func observe(waits observer: @escaping @Sendable (Duration) -> Void) -> SQL.Observation.Subscription {
            engine.waits.observe { observer($0.duration) }
        }
    }

    extension PostgreSQL.Database {
        public var configuration: PostgreSQL.Configuration { engine.configuration }

        public func close() async {
            await engine.close()
        }
    }

    extension PostgreSQL.Database {
        @_disfavoredOverload
        nonisolated(nonsending) public func read<T>(
            // swift-linter:disable:next untyped throws
            // REASON: a body may throw any error, and it comes out unchanged; typed throws cannot say "the body's error or the database's".
            _ body: sending (borrowing PostgreSQL.Connection) throws -> sending T
                // swift-linter:disable:next untyped throws
                // REASON: what the body throws comes out unchanged, and the database's failures as PostgreSQL.Error.
        ) async throws -> sending T {
            do throws(Fault<any Swift.Error>) {
                return try await engine.run(begin: "BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw failure
                case .body(let thrown, let original): throw original ?? thrown
                }
            }
        }

        nonisolated(nonsending) public func read<T>(
            _ body: sending (borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> sending T
        ) async throws(PostgreSQL.Error) -> sending T {
            do throws(Fault<PostgreSQL.Error>) {
                return try await engine.run(begin: "BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure), .body(let failure, _): throw failure
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<T>(
            // swift-linter:disable:next untyped throws
            // REASON: a body may throw any error, and it comes out unchanged; typed throws cannot say "the body's error or the database's".
            _ body: sending (borrowing PostgreSQL.Connection) throws -> sending T
                // swift-linter:disable:next untyped throws
                // REASON: what the body throws comes out unchanged, and the database's failures as PostgreSQL.Error.
        ) async throws -> sending T {
            do throws(Fault<any Swift.Error>) {
                return try await engine.run(begin: "BEGIN", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw failure
                case .body(let thrown, let original): throw original ?? thrown
                }
            }
        }

        nonisolated(nonsending) public func write<T>(
            _ body: sending (borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> sending T
        ) async throws(PostgreSQL.Error) -> sending T {
            do throws(Fault<PostgreSQL.Error>) {
                return try await engine.run(begin: "BEGIN", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure), .body(let failure, _): throw failure
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<T>(
            isolation: PostgreSQL.Isolation,
            // swift-linter:disable:next untyped throws
            // REASON: a body may throw any error, and it comes out unchanged; typed throws cannot say "the body's error or the database's".
            _ body: sending (borrowing PostgreSQL.Connection) throws -> sending T
                // swift-linter:disable:next untyped throws
                // REASON: what the body throws comes out unchanged, and the database's failures as PostgreSQL.Error.
        ) async throws -> sending T {
            do throws(Fault<any Swift.Error>) {
                return try await engine.run(begin: isolation.begin, end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw failure
                case .body(let thrown, let original): throw original ?? thrown
                }
            }
        }

        nonisolated(nonsending) public func write<T>(
            isolation: PostgreSQL.Isolation,
            _ body: sending (borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> sending T
        ) async throws(PostgreSQL.Error) -> sending T {
            do throws(Fault<PostgreSQL.Error>) {
                return try await engine.run(begin: isolation.begin, end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure), .body(let failure, _): throw failure
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<T>(
            transaction: PostgreSQL.Database.Transaction,
            // swift-linter:disable:next untyped throws
            // REASON: a body may throw any error, and it comes out unchanged; typed throws cannot say "the body's error or the database's".
            _ body: sending (borrowing PostgreSQL.Connection) throws -> sending T
                // swift-linter:disable:next untyped throws
                // REASON: what the body throws comes out unchanged, and the database's failures as PostgreSQL.Error.
        ) async throws -> sending T {
            do throws(Fault<any Swift.Error>) {
                return try await engine.run(begin: transaction.begin, end: transaction.end, body)
            } catch {
                switch error {
                case .database(let failure): throw failure
                case .body(let thrown, let original): throw original ?? thrown
                }
            }
        }

        nonisolated(nonsending) public func write<T>(
            transaction: PostgreSQL.Database.Transaction,
            _ body: sending (borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) -> sending T
        ) async throws(PostgreSQL.Error) -> sending T {
            do throws(Fault<PostgreSQL.Error>) {
                return try await engine.run(begin: transaction.begin, end: transaction.end, body)
            } catch {
                switch error {
                case .database(let failure), .body(let failure, _): throw failure
                }
            }
        }
    }

    extension PostgreSQL.Database {
        @_disfavoredOverload
        nonisolated(nonsending) public func read<Value, Thrown: Swift.Error>(
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(ISO.`9075`.Failure<Thrown>) -> sending Value {
            do throws(Fault<Thrown>) {
                return try await engine.run(begin: "BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw .database(ISO.`9075`.Error(failure))
                case .body(let thrown, _): throw .body(thrown)
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<Value, Thrown: Swift.Error>(
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(ISO.`9075`.Failure<Thrown>) -> sending Value {
            do throws(Fault<Thrown>) {
                return try await engine.run(begin: "BEGIN", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw .database(ISO.`9075`.Error(failure))
                case .body(let thrown, _): throw .body(thrown)
                }
            }
        }

        @_disfavoredOverload
        // swift-linter:disable:next compound identifier
        // REASON: the witness of ISO.`9075`.Database's withRollback(_:), a requirement of iso-9075.
        nonisolated(nonsending) public func withRollback<Value, Thrown: Swift.Error>(
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(ISO.`9075`.Failure<Thrown>) -> sending Value {
            do throws(Fault<Thrown>) {
                return try await engine.run(begin: "BEGIN", end: "ROLLBACK", body)
            } catch {
                switch error {
                case .database(let failure): throw .database(ISO.`9075`.Error(failure))
                case .body(let thrown, _): throw .body(thrown)
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<Value>(
            isolation: PostgreSQL.Isolation,
            _ body: sending (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> sending Value
        ) async throws(ISO.`9075`.Error) -> sending Value {
            do throws(Fault<ISO.`9075`.Error>) {
                return try await engine.run(begin: isolation.begin, end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure): throw ISO.`9075`.Error(failure)
                case .body(let thrown, _): throw thrown
                }
            }
        }

        @_disfavoredOverload
        nonisolated(nonsending) public func write<Value>(
            transaction: PostgreSQL.Database.Transaction,
            _ body: sending (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> sending Value
        ) async throws(ISO.`9075`.Error) -> sending Value {
            do throws(Fault<ISO.`9075`.Error>) {
                return try await engine.run(begin: transaction.begin, end: transaction.end, body)
            } catch {
                switch error {
                case .database(let failure): throw ISO.`9075`.Error(failure)
                case .body(let thrown, _): throw thrown
                }
            }
        }
    }

#endif
