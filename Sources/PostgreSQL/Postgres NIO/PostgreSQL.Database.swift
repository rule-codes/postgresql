#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    internal import NIOPosix
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL {
        /// A PostgreSQL database: a pool of up to ``PostgreSQL/Configuration/poolSize`` connections to one server.
        ///
        /// A read or a write lends a connection of the pool to its body, inside a transaction, on a thread of the
        /// database's own: the body is synchronous, and a connection's statements block that thread, never a
        /// task's. The body is `sending` and so is its result, so neither has to be Sendable; a body returns values
        /// it made, not ones it captured. Each scope comes in three forms: one whose body throws anything, one whose
        /// body throws ``PostgreSQL/Error``, and the ones of the call-level interface, whose body throws
        /// `ISO_9075.Error` or an error of its own; swift-sql's `Migrator` runs on those.
        ///
        /// The database connects on first use, and closes its connections when ``close()`` is called or the last copy
        /// of it is gone.
        public struct Database: ISO.`9075`.Database, Sendable {
            package let engine: Engine

            /// A database for `configuration` whose acquire timeout runs on `clock`. Connects on first use.
            ///
            /// - Throws: ``PostgreSQL/Error/Kind/tls`` when a root certificate can't be read.
            public init<Timer: Clock<Duration>>(
                configuration: PostgreSQL.Configuration,
                clock: Timer = ContinuousClock()
            ) throws(PostgreSQL.Error) {
                self.engine = Engine(configuration: configuration, clock: clock, client: try configuration.client())
            }
        }
    }

    extension PostgreSQL.Database {
        /// The configuration the database was made with.
        public var configuration: PostgreSQL.Configuration { engine.configuration }

        /// Closes every connection. A read or write after this throws
        /// ``PostgreSQL/Error/Kind/closed``.
        public func close() async {
            await engine.close()
        }
    }

    extension PostgreSQL.Database {
        /// Runs `body` in a read-only transaction. What `body` throws comes out unchanged, but for the connection's
        /// own errors, which come out as the ``PostgreSQL/Error`` they were, as a failure of the database does.
        @_disfavoredOverload
        nonisolated(nonsending) public func read<T>(
            // swift-linter:disable:next untyped throws
            // REASON: a body may throw any error, and it comes out unchanged; typed throws cannot say "the body's error or the database's".
            _ body: sending (borrowing PostgreSQL.Connection) throws -> sending T
                // swift-linter:disable:next untyped throws
                // REASON: what the body throws comes out unchanged, and the database's failures as PostgreSQL.Error.
        ) async throws -> sending T {
            do throws(Fault<any Swift.Error>) {
                return try await engine.run(begin: "BEGIN TRANSACTION READ ONLY", end: "COMMIT", body)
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
                return try await engine.run(begin: "BEGIN TRANSACTION READ ONLY", end: "COMMIT", body)
            } catch {
                switch error {
                case .database(let failure), .body(let failure, _): throw failure
                }
            }
        }

        /// Runs `body` in a transaction, committed when `body` returns and rolled back when it throws.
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

        /// Runs `body` in a transaction at `isolation`.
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

        /// Runs `body` on a connection of the pool, in a transaction of its own when `transaction` is
        /// ``Transaction/opened``. With ``Transaction/omitted`` what it executes commits statement by statement,
        /// unless it opens a transaction itself.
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
                return try await engine.run(begin: "BEGIN TRANSACTION READ ONLY", end: "COMMIT", body)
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

    extension PostgreSQL.Database.Engine {
        /// Leases a connection of the pool, waiting at most the configured acquire timeout for one, and runs `body`
        /// on it on one of the database's threads, between `begin` and `end`. The connection goes back to the pool
        /// when the body is over, and not earlier, also when the task is cancelled.
        nonisolated(nonsending) func run<Value, Thrown: Swift.Error>(
            begin: ISO.`9075`.Fragment?,
            end: ISO.`9075`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            let lease: Lease
            do throws(PostgreSQL.Error) {
                lease = try await self.lease()
            } catch {
                throw .database(error)
            }
            defer { lease.release() }
            let thread = workers.lease()
            defer { workers.release(thread) }
            return try await thread.worker.run(
                on: PostgreSQL.Connection.Core(
                    lease.connection,
                    closing: closings.closing(of: lease.connection),
                    logger: logger,
                    limit: configuration.timeout.statement
                ),
                begin: begin,
                end: end,
                body
            )
        }
    }

    extension PostgreSQL.Database.Engine {
        /// Why a connection can't be opened right now, found by opening one outside the pool; `nil` when it opens. A
        /// configuration the engine can't connect with, such as an unreadable root certificate, is that reason too.
        func connectFailure() async -> PostgreSQL.Error? {
            do throws(PostgreSQL.Error) {
                try await probe()
                return nil
            } catch {
                return error
            }
        }

        /// Opens one connection outside the pool and closes it again.
        private func probe() async throws(PostgreSQL.Error) {
            let configuration = try configuration.connection()
            let connection: PostgresConnection
            do {
                connection = try await PostgresConnection.connect(
                    on: MultiThreadedEventLoopGroup.singleton.any(),
                    configuration: configuration,
                    id: 0,
                    logger: logger
                )
            } catch {
                throw PostgreSQL.Error.translated(error)
            }
            do { try await connection.close() } catch {}
        }
    }
#endif
