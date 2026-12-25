#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import ISO_9075_3

    extension PostgreSQL.Database.Engine {
        nonisolated(nonsending) func run<Value, Thrown: Swift.Error>(
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            // SAFETY: `work` is only read by one worker thread at a time, which this call awaits before it returns or tries again.
            nonisolated(unsafe) let work = body
            var attempts = 0
            while true {
                attempts += 1
                let lease: Lease
                do throws(PostgreSQL.Error) {
                    lease = try await self.lease()
                } catch {
                    throw .database(error)
                }
                let (outcome, unanswered) = await attempt(on: lease, begin: begin, end: end, unsafe work)
                await lease.release()
                if case .failure(.database(let error)) = outcome,
                    Self.retries(error, idle: lease.idle, began: begin != nil, unanswered: unanswered),
                    attempts <= pool.size, !Task.isCancelled
                {
                    continue
                }
                return try outcome.get()
            }
        }

        static func retries(_ error: PostgreSQL.Error, idle: Bool, began: Bool, unanswered: Bool) -> Bool {
            idle && began && unanswered && error.kind == .closed
        }

        nonisolated(nonsending) private func attempt<Value, Thrown: Swift.Error>(
            on lease: Lease,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async -> sending (Result<Value, PostgreSQL.Database.Fault<Thrown>>, unanswered: Bool) {
            let thread = workers.lease()
            defer { workers.release(thread) }
            let core = PostgreSQL.Connection.Core(lease.session, limit: configuration.timeout.statement, observers: observers)
            let stopping = PostgreSQL.Database.Stopping()
            // SAFETY: `work` is only read by the worker thread, which this call awaits before it returns.
            nonisolated(unsafe) let work = body
            let outcome = await withTaskCancellationHandler {
                await Self.outcome(of: thread.worker, on: core, begin: begin, end: end, unsafe work)
            } onCancel: {
                stopping.start { await self.stop(core) }
            }
            if await !stopping.ended() { lease.session.breaks() }
            return (outcome, !core.hasAnswered)
        }

        private static func outcome<Value, Thrown: Swift.Error>(
            of worker: PostgreSQL.Database.Worker,
            on core: PostgreSQL.Connection.Core,
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async -> sending Result<Value, PostgreSQL.Database.Fault<Thrown>> {
            do throws(PostgreSQL.Database.Fault<Thrown>) {
                return .success(try await worker.run(on: core, begin: begin, end: end, body))
            } catch {
                return .failure(error)
            }
        }
    }

    extension PostgreSQL.Database.Engine {
        private func stop(_ core: PostgreSQL.Connection.Core) async -> Bool {
            guard core.isAsking else { return true }
            let session = core.session
            let clock = ContinuousClock()
            let asking = Task {
                do throws(PostgreSQL.Error) {
                    try await PostgreSQL.Link.cancel(configuration, process: session.process, key: session.key, io: io)
                    return true
                } catch {
                    return false
                }
            }
            let limit = Task {
                do { try await clock.sleep(for: .seconds(1)) } catch { return }
                asking.cancel()
            }
            let isProcessed = await asking.value
            limit.cancel()
            let deadline = clock.now + .seconds(1)
            while core.isAsking, clock.now < deadline {
                do { try await clock.sleep(for: .milliseconds(10)) } catch { break }
            }
            if core.isAsking { core.abandon() }
            return isProcessed
        }
    }
#endif
