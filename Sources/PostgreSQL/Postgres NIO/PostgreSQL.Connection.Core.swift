#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import ISO_9075_Call_Level_Interface
    package import Logging
    internal import NIOCore
    package import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Connection {
        /// What a lease of the pool gives: the engine's connection, and the errors it reported. Sendable, as the
        /// engine's connection is; the lent ``PostgreSQL/Connection`` over it is what a body sees.
        package final class Core: Sendable {
            package let postgres: PostgresConnection
            let logger: Logger
            let failures: Failures
            let limit: Duration
            let closing: PostgreSQL.Connection.Closing
            private let abandoned = Atomic<Bool>(false)

            /// A core whose statements each wait at most `limit` for the server's answer, and are failed by
            /// `closing` when the connection closes first.
            package init(_ postgres: PostgresConnection, closing: PostgreSQL.Connection.Closing, logger: Logger, limit: Duration) {
                self.postgres = postgres
                self.closing = closing
                self.logger = logger
                self.failures = Failures()
                self.limit = limit
            }
        }
    }

    extension PostgreSQL.Connection.Core {
        /// Whether a statement outwaited ``limit``: the connection was then closed, and its transaction is gone
        /// with it, so there is nothing to roll back.
        var isAbandoned: Bool { abandoned.load(ordering: .acquiring) }

        /// Closes the connection, so the pool opens a new one in its place: for a connection whose transaction
        /// state is unknown.
        func discard() -> String {
            do throws(PostgreSQL.Error) {
                try waiting(for: postgres.close(), statement: nil)
                return "the connection was closed"
            } catch {
                return "closing the connection failed: \(error)"
            }
        }

        func result(_ statement: ISO.`9075`.Rendering) throws(ISO.`9075`.Error) -> PostgresQueryResult {
            let query = try PostgresQuery(statement)
            do throws(PostgreSQL.Error) {
                return try waiting(for: postgres.query(query, logger: logger), statement: statement.sql)
            } catch {
                let reported = ISO.`9075`.Error(error)
                failures.record(error, as: reported)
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
        func waiting<Value: Sendable>(
            for future: EventLoopFuture<Value>,
            statement: String?
        ) throws(PostgreSQL.Error) -> Value {
            let promise = postgres.eventLoop.makePromise(of: Value.self)
            future.cascade(to: promise)
            closing.watch {
                promise.fail(
                    PostgreSQL.Error(
                        kind: .closed,
                        message: "the connection closed before the server answered",
                        statement: statement
                    )
                )
            }
            defer { closing.withdraw() }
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
                throw failed(error, statement: statement)
            }
        }

        /// The error a statement failed with, once the connection is closed if the statement outwaited ``limit``.
        private func failed(_ error: any Swift.Error, statement: String?) -> PostgreSQL.Error {
            if isAbandoned {
                do { try postgres.closeFuture.wait() } catch {}
            }
            return PostgreSQL.Error.translated(error, statement: statement)
        }
    }
#endif
