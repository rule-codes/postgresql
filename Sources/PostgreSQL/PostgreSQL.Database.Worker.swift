#if Socket && !os(Windows)
    internal import Ownership
    internal import Thread
    internal import ISO_9075_3
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        actor Worker {
            nonisolated let executor: Thread.Executor

            init() {
                self.executor = Thread.Executor()
            }
        }
    }

    extension PostgreSQL.Database.Worker {
        nonisolated var unownedExecutor: UnownedSerialExecutor {
            unsafe executor.asUnownedSerialExecutor()
        }

        func run<Value, Thrown: Swift.Error>(
            on lent: consuming sending PostgreSQL.Database.Engine.Lease,
            within path: ISO.`9075`.`2`.Fragment?,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            var lease = lent
            let engine = lease.engine
            var core = lease.core()
            var outcome = await Self.attempt(on: core, of: engine, within: path, begin: begin, end: end, body)
            if case .failure(.database(let error)) = outcome,
                PostgreSQL.Database.Engine.retries(error, idle: lease.idle, began: begin != nil, unanswered: !core.hasAnswered),
                !Task.isCancelled
            {
                do throws(PostgreSQL.Error) {
                    try await lease.renew()
                    core = lease.core()
                    outcome = await Self.attempt(on: core, of: engine, within: path, begin: begin, end: end, body)
                } catch {
                    outcome = .failure(.database(error))
                }
            }
            engine.workers.release(self)
            await lease.release()
            switch outcome {
            case .success(let value): return value
            case .failure(let error): throw error
            }
        }

        nonisolated(nonsending) private static func attempt<Value, Thrown: Swift.Error>(
            on core: PostgreSQL.Connection.Core,
            of engine: PostgreSQL.Database.Engine,
            within path: ISO.`9075`.`2`.Fragment?,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async -> sending Result<Value, PostgreSQL.Database.Fault<Thrown>> {
            let stopping = PostgreSQL.Database.Stopping()
            let answer = Ownership.Slot<Result<Value, PostgreSQL.Database.Fault<Thrown>>>()
            await withTaskCancellationHandler {
                do throws(PostgreSQL.Database.Fault<Thrown>) {
                    _ = answer.store(.success(try transact(on: core, within: path, begin: begin, end: end, body)))
                } catch {
                    _ = answer.store(.failure(error))
                }
            } onCancel: {
                stopping.start { await engine.stop(core) }
            }
            if await !stopping.ended() { core.session.breaks() }
            return answer.take(__unchecked: ())
        }

        private static func transact<Value, Thrown: Swift.Error>(
            on core: PostgreSQL.Connection.Core,
            within path: ISO.`9075`.`2`.Fragment?,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            do throws(PostgreSQL.Error) {
                if let begin { try core.run(begin) }
            } catch {
                throw .database(error)
            }
            if let path {
                guard begin != nil else {
                    throw .database(PostgreSQL.Error(kind: .server, message: "a database confined to a schema runs every statement in a transaction"))
                }
                do throws(PostgreSQL.Error) {
                    try core.run(path)
                } catch {
                    throw .database(rollback(core, after: "\(error)") ?? error)
                }
            }
            let value: Value
            do throws(Thrown) {
                value = try body(PostgreSQL.Connection(core))
            } catch {
                if begin != nil, let failure = rollback(core, after: "\(error)") { throw .database(failure) }
                throw .body(error)
            }
            guard let end else { return value }
            if Task.isCancelled {
                let cancelled = PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled: rolled back")
                throw .database(rollback(core, after: "\(cancelled)") ?? cancelled)
            }
            do throws(PostgreSQL.Error) {
                try core.run(end)
            } catch {
                throw .database(rollback(core, after: "\(error)") ?? error)
            }
            return value
        }

        private static func undo(_ core: PostgreSQL.Connection.Core) throws(PostgreSQL.Error) {
            do throws(PostgreSQL.Error) {
                try core.run("ROLLBACK")
            } catch {
                guard error.code == .queryCanceled else { throw error }
                try core.run("ROLLBACK")
            }
        }

        private static func rollback(_ core: PostgreSQL.Connection.Core, after reason: Swift.String) -> PostgreSQL.Error? {
            guard !core.isAbandoned else { return nil }
            do throws(PostgreSQL.Error) {
                try undo(core)
                return nil
            } catch {
                return PostgreSQL.Error(
                    kind: .closed,
                    message: "\(reason); ROLLBACK failed (\(error)) and \(core.discard())"
                )
            }
        }
    }
#endif
