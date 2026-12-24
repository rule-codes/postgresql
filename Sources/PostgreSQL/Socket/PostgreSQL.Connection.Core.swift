#if Socket && !os(Windows)
    internal import Cardinal
    internal import ISO_9075_2
    internal import ISO_9075_3
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import SQL
    internal import Synchronization
    internal import Thread

    extension PostgreSQL.Connection {
        package final class Core: Sendable {
            let session: PostgreSQL.Session
            let failures: Failures
            let limit: Duration
            let observers: SQL.Observation.Observers
            private let abandoned = Atomic<Bool>(false)
            private let finishing = Atomic<Bool>(false)
            private let asking = Atomic<Bool>(false)
            private let answered = Atomic<Bool>(false)
            // SAFETY: set and cleared around a synchronous wait on the worker's thread and read by abandon(); no await inside.
            private let current = Mutex<Task<Void, Never>?>(nil)

            init(_ session: PostgreSQL.Session, limit: Duration, observers: SQL.Observation.Observers) {
                self.session = session
                self.failures = Failures()
                self.limit = limit
                self.observers = observers
            }
        }
    }

    extension PostgreSQL.Connection.Core {
        var isAbandoned: Bool { abandoned.load(ordering: .acquiring) }

        var isAsking: Bool { asking.load(ordering: .sequentiallyConsistent) }

        var hasAnswered: Bool { answered.load(ordering: .acquiring) }

        func discard() -> Swift.String {
            abandon()
            return "the connection was closed"
        }

        func abandon() {
            abandoned.store(true, ordering: .releasing)
            session.breaks()
            current.withLock { $0 }?.cancel()
        }

        func result(_ statement: ISO.`9075`.`2`.Rendering) throws(ISO.`9075`.`3`.Error) -> PostgreSQL.Link.Outcome {
            if finishing.load(ordering: .sequentiallyConsistent) { return try answer(statement) }
            return try observers.measure(statement.sql) { () throws(ISO.`9075`.`3`.Error) in
                try answer(statement)
            } rows: {
                Cardinal(UInt(clamping: $0.count ?? 0))
            }
        }

        private func answer(_ statement: ISO.`9075`.`2`.Rendering) throws(ISO.`9075`.`3`.Error) -> PostgreSQL.Link.Outcome {
            let values = try PostgreSQL.Wire.Value.bound(statement)
            do throws(PostgreSQL.Error) {
                asking.store(true, ordering: .sequentiallyConsistent)
                if !finishing.load(ordering: .sequentiallyConsistent), Task.isCancelled {
                    asking.store(false, ordering: .sequentiallyConsistent)
                    throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled", statement: statement.sql)
                }
                return try waiting(statement.sql, values: values)
            } catch {
                let reported = ISO.`9075`.`3`.Error(error)
                failures.record(error, as: reported)
                throw reported
            }
        }

        func run(_ fragment: ISO.`9075`.`2`.Fragment) throws(PostgreSQL.Error) {
            finishing.store(true, ordering: .sequentiallyConsistent)
            defer { finishing.store(false, ordering: .sequentiallyConsistent) }
            do throws(ISO.`9075`.`3`.Error) {
                _ = try PostgreSQL.Connection(self).execute(fragment)
            } catch {
                throw failure(of: error)
            }
        }

        func failure(of error: ISO.`9075`.`3`.Error) -> PostgreSQL.Error {
            failures.original(of: error) ?? PostgreSQL.Error(error)
        }

        private func waiting(_ sql: Swift.String, values: [PostgreSQL.Wire.Value]) throws(PostgreSQL.Error) -> PostgreSQL.Link.Outcome {
            asking.store(true, ordering: .sequentiallyConsistent)
            defer { asking.store(false, ordering: .sequentiallyConsistent) }
            guard !isAbandoned else {
                throw PostgreSQL.Error(kind: .closed, message: "the connection closed before the server answered", statement: sql)
            }
            let gate = Thread.Gate()
            let box = Outcome.Box()
            let session = session
            let task = Task {
                box.put(await Self.exchange(sql, values: values, on: session))
                gate.open()
            }
            current.withLock { $0 = task }
            defer { current.withLock { $0 = nil } }
            if !gate.wait(timeout: limit) {
                abandoned.store(true, ordering: .releasing)
                session.breaks()
                task.cancel()
                gate.wait()
                throw PostgreSQL.Error(
                    kind: .timeout,
                    message: "the server did not answer in \(limit): the connection was closed",
                    statement: sql
                )
            }
            let outcome = try box.take().get()
            answered.store(true, ordering: .releasing)
            if let failure = outcome.failure { throw failure }
            return outcome
        }

        private static func exchange(
            _ sql: Swift.String,
            values: [PostgreSQL.Wire.Value],
            on session: PostgreSQL.Session
        ) async -> Result<PostgreSQL.Link.Outcome, PostgreSQL.Error> {
            guard !session.isBroken, var link = session.slot.take() else {
                return .failure(PostgreSQL.Error(kind: .closed, message: "the connection closed before the server answered", statement: sql))
            }
            do throws(PostgreSQL.Error) {
                let outcome = try await link.run(sql, values: values)
                if session.isBroken {
                    await link.close()
                } else if let refused = session.slot.store(link) {
                    await refused.close()
                }
                return .success(outcome)
            } catch {
                session.breaks()
                await link.close()
                var error = error
                if error.kind == .cancelled {
                    error = PostgreSQL.Error(kind: .closed, message: "the connection was closed while the server answered")
                }
                error.statement = sql
                return .failure(error)
            }
        }
    }
#endif
