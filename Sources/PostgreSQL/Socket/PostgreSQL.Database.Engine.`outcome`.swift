#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import ISO_9075_Call_Level_Interface

    extension PostgreSQL.Database.Engine {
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
            let core = PostgreSQL.Connection.Core(lease.session, limit: configuration.timeout.statement, observers: observers)
            let stopping = PostgreSQL.Database.Stopping()
            // SAFETY: `work` is only read by the worker thread, which this call awaits before it returns.
            nonisolated(unsafe) let work = body
            let outcome = await withTaskCancellationHandler {
                await Self.outcome(of: thread.worker, on: core, begin: begin, end: end, unsafe work)
            } onCancel: {
                stopping.start { await self.stop(core) }
            }
            await stopping.ended()
            return try outcome.get()
        }

        private static func outcome<Value, Thrown: Swift.Error>(
            of worker: PostgreSQL.Database.Worker,
            on core: PostgreSQL.Connection.Core,
            begin: ISO.`9075`.Fragment?,
            end: ISO.`9075`.Fragment?,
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
        private func stop(_ core: PostgreSQL.Connection.Core) async {
            guard core.isAsking else { return }
            let session = core.session
            do throws(PostgreSQL.Error) {
                try await PostgreSQL.Link.cancel(process: session.process, key: session.key, configuration, io: io)
            } catch {}
            let clock = ContinuousClock()
            let deadline = clock.now + .seconds(1)
            while core.isAsking, clock.now < deadline {
                do { try await clock.sleep(for: .milliseconds(10)) } catch { break }
            }
            if core.isAsking { core.abandon() }
        }
    }
#endif
