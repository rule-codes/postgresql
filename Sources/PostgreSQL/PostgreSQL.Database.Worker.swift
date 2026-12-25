#if Socket && !os(Windows)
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
            on core: PostgreSQL.Connection.Core,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            do throws(PostgreSQL.Error) {
                if let begin { try core.run(begin) }
            } catch {
                throw .database(error)
            }
            let value: Value
            do throws(Thrown) {
                value = try body(PostgreSQL.Connection(core))
            } catch {
                if begin != nil, let failure = Self.rollback(core, after: "\(error)") { throw .database(failure) }
                throw .body(error)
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
                try Self.undo(core)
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
