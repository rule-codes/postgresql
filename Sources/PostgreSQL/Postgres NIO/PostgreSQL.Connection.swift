#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    package import PostgresNIO
    internal import Synchronization

    extension PostgreSQL {
        /// One open connection, lent to the body of a ``PostgreSQL/Database`` read or write for as long as the body
        /// runs: what every typed statement executes against.
        ///
        /// A connection is neither copyable nor escapable. A body cannot return it, store it, or capture it in a task
        /// or an escaping closure, so no statement runs on it after it went back to the pool.
        public struct Connection: ISO.`9075`.Connection, ~Copyable, ~Escapable {
            let core: Core

            @_lifetime(borrow core)
            init(_ core: borrowing Core) {
                self.core = copy core
            }

            public var dialect: PostgreSQL { PostgreSQL() }

            public func execute(_ statement: ISO.`9075`.Rendering) throws(ISO.`9075`.Error) -> Int {
                statement.sql.isEmpty ? 0 : try core.result(statement).metadata.rows ?? 0
            }

            public func fetchAll<Value>(
                _ statement: ISO.`9075`.Rendering,
                decode: (PostgreSQL.Row) throws(ISO.`9075`.Error) -> Value
            ) throws(ISO.`9075`.Error) -> [Value] {
                statement.sql.isEmpty
                    ? []
                    : try core.result(statement).rows.map { row throws(ISO.`9075`.Error) in try decode(PostgreSQL.Row(row)) }
            }
        }
    }

    @available(*, unavailable)
    extension PostgreSQL.Connection: Sendable {}

    extension PostgreSQL.Connection {
        /// What a lease of the pool gives: the engine's connection, and the errors it reported. Sendable, as the
        /// engine's connection is; the lent ``PostgreSQL/Connection`` over it is what a body sees.
        package final class Core: Sendable {
            package let postgres: PostgresConnection
            let logger: Logger
            let failures: Failures
            let limit: Duration
            private let abandoned = Atomic<Bool>(false)

            /// A core whose statements each wait at most `limit` for the server's answer.
            package init(_ postgres: PostgresConnection, logger: Logger, limit: Duration) {
                self.postgres = postgres
                self.logger = logger
                self.failures = Failures()
                self.limit = limit
            }

            /// Whether a statement outwaited ``limit``: the connection was then closed, and its transaction is gone
            /// with it, so there is nothing to roll back.
            var isAbandoned: Bool { abandoned.load(ordering: .acquiring) }

            /// Closes the connection, so the pool opens a new one in its place: for a connection whose transaction
            /// state is unknown.
            func discard() -> String {
                do {
                    try waiting(for: postgres.close(), statement: nil)
                    return "the connection was closed"
                } catch {
                    return "closing the connection failed: \(error)"
                }
            }

            func result(_ statement: ISO.`9075`.Rendering) throws(ISO.`9075`.Error) -> PostgresQueryResult {
                let query = try PostgresQuery(statement)
                do {
                    return try waiting(for: postgres.query(query, logger: logger), statement: statement.sql)
                } catch {
                    let failure = PostgreSQL.Error.translated(error, statement: statement.sql)
                    let reported = ISO.`9075`.Error(failure)
                    failures.record(failure, as: reported)
                    throw reported
                }
            }

            /// Executes `fragment`, throwing what fails as ``PostgreSQL/Error``.
            func run(_ fragment: ISO.`9075`.Fragment) throws(PostgreSQL.Error) {
                do throws(ISO.`9075`.Error) {
                    _ = try PostgreSQL.Connection(self).execute(fragment)
                } catch {
                    throw failures.original(of: error) ?? PostgreSQL.Error(error)
                }
            }

            /// Blocks until `future` completes, until the connection closes, or until ``limit`` has passed, whichever
            /// is first.
            ///
            /// When the server ends a TLS connection while a statement runs, PostgresNIO can close the channel
            /// without failing that statement's future (#26), and a bare `wait()` then blocks its thread for ever.
            /// When the other end goes silent without closing, nothing ends the wait but the limit (#37): it then
            /// fails with ``PostgreSQL/Error/Kind/timeout`` and closes the connection, so the pool opens a new one
            /// in its place. It returns once the connection is closed: the pool would otherwise lend it again while it
            /// closes.
            func waiting<Value: Sendable>(for future: EventLoopFuture<Value>, statement: String?) throws -> Value {
                let promise = postgres.eventLoop.makePromise(of: Value.self)
                future.cascade(to: promise)
                postgres.closeFuture.whenComplete { _ in
                    promise.fail(
                        PostgreSQL.Error(
                            kind: .closed,
                            message: "the connection closed before the server answered",
                            statement: statement
                        )
                    )
                }
                let (limit, postgres) = (limit, postgres)
                let timer = postgres.eventLoop.scheduleTask(in: TimeAmount(limit)) { [self] in
                    abandoned.store(true, ordering: .releasing)
                    promise.fail(
                        PostgreSQL.Error(
                            kind: .timeout,
                            message: "the server did not answer in \(limit): the connection was closed",
                            statement: statement
                        )
                    )
                    postgres.close().whenComplete { _ in }
                }
                promise.futureResult.whenComplete { _ in timer.cancel() }
                do {
                    return try promise.futureResult.wait()
                } catch {
                    if isAbandoned {
                        do { try postgres.closeFuture.wait() } catch {}
                    }
                    throw error
                }
            }
        }
    }

    extension PostgreSQL.Connection {
        /// The server's errors this connection reported as `ISO_9075.Error`, kept so that a read or write whose closure
        /// lets one escape throws it as the ``PostgreSQL/Error`` it was, SQLSTATE code included.
        final class Failures: Sendable {
            private let last = Mutex<(PostgreSQL.Error, ISO.`9075`.Error)?>(nil)

            func record(_ failure: PostgreSQL.Error, as reported: ISO.`9075`.Error) {
                last.withLock { $0 = (failure, reported) }
            }

            /// The ``PostgreSQL/Error`` that `error` reported, when it is the last one this connection threw.
            func original(of error: ISO.`9075`.Error) -> PostgreSQL.Error? {
                last.withLock { last in last.flatMap { $0.1 == error ? $0.0 : nil } }
            }
        }
    }

    extension PostgreSQL.Connection {
        public func withSavepoint<Value>(
            _ name: String,
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            let savepoint = ISO.`9075`.Identifier(name)
            _ = try execute("SAVEPOINT \(savepoint)")
            do {
                let value = try body(self)
                _ = try execute("RELEASE SAVEPOINT \(savepoint)")
                return value
            } catch {
                do {
                    _ = try execute("ROLLBACK TO SAVEPOINT \(savepoint)")
                } catch let rollback {
                    throw .transaction("\(error); rolling back to savepoint \(name) failed: \(rollback)")
                }
                throw error
            }
        }

        public func withSavepoint<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            try withSavepoint("savepoint_\(PostgreSQL.Connection.names.add(1, ordering: .relaxed).newValue)", body)
        }

        static let names = Atomic<Int>(0)
    }
#endif
