#if PostgresNIO && !os(Windows)
    internal import Thread_Executor
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization
    internal import Thread_Actor

    extension PostgreSQL.Database {

        /// One thread that bodies run on: an actor whose executor is a thread of its own. A body is synchronous and
        /// its statements block, so it runs here and never on a thread of the cooperative pool. The body runs inside
        /// the caller's task, so it can ask whether that task was cancelled.
        actor Worker {
            nonisolated let executor: Kernel.Thread.Executor

            init() {
                self.executor = Kernel.Thread.Executor()
            }

            nonisolated var unownedExecutor: UnownedSerialExecutor {
                unsafe executor.asUnownedSerialExecutor()
            }

            /// Opens `begin`, lends the connection to `body`, and ends with `end`; rolls back when `body` throws or
            /// the task was cancelled meanwhile. The body comes in by `sending` and its result leaves by `sending`.
            func run<Value, Thrown: Swift.Error>(
                on core: PostgreSQL.Connection.Core,
                begin: ISO.`9075`.Fragment?,
                end: ISO.`9075`.Fragment?,
                _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
            ) throws(Fault<Thrown>) -> sending Value {
                do throws(PostgreSQL.Error) {
                    if let begin { try core.run(begin) }
                } catch {
                    throw .database(error)
                }
                let value: Value
                do throws(Thrown) {
                    value = try body(PostgreSQL.Connection(core))
                } catch {
                    let original = (error as? ISO.`9075`.Error).flatMap { core.failures.original(of: $0) }
                    if begin != nil, let failure = Self.rollback(core, after: "\(error)") { throw .database(failure) }
                    throw .body(error, original: original)
                }
                guard let end else { return value }
                if Task.isCancelled {
                    let cancelled = PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled: rolled back")
                    throw .database(Self.rollback(core, after: "\(cancelled)") ?? cancelled)
                }
                do throws(PostgreSQL.Error) {
                    try core.run(end)
                } catch {
                    throw .database(Self.rollback(core, after: "\(error)") ?? error)
                }
                return value
            }

            /// Rolls back. When that fails, closes the connection and gives the failure to throw in place of `reason`.
            /// A connection abandoned after a statement outwaited its limit is closed already, and its transaction with
            /// it: nothing is rolled back, and what failed is thrown as it was.
            private static func rollback(_ core: PostgreSQL.Connection.Core, after reason: Swift.String) -> PostgreSQL.Error? {
                guard !core.isAbandoned else { return nil }
                do throws(PostgreSQL.Error) {
                    try core.run("ROLLBACK")
                    return nil
                } catch {
                    return PostgreSQL.Error(
                        kind: .closed,
                        message: "\(reason); ROLLBACK failed (\(error)) and \(core.discard())"
                    )
                }
            }
        }
    }
#endif
