#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import SQL
    internal import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    internal import NIOPosix
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Database.Engine {
        convenience init(
            configuration: PostgreSQL.Configuration,
            clock: some Clock<Duration>,
            observer: (@Sendable (SQL.Observation) -> Void)?
        ) throws(PostgreSQL.Error) {
            self.init(configuration: configuration, clock: clock, observer: observer, client: try configuration.client())
        }
    }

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
            let closing = closings.closing(of: lease.connection)
            await identify(lease.connection, in: closing)
            let thread = workers.lease()
            defer { workers.release(thread) }
            let core = PostgreSQL.Connection.Core(
                lease.connection,
                closing: closing,
                logger: logger,
                limit: configuration.timeout.statement,
                observing: observing
            )
            let stopping = PostgreSQL.Database.Stopping()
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
        private func identify(_ connection: PostgresConnection, in closing: PostgreSQL.Connection.Closing) async {
            guard closing.backend.load(ordering: .acquiring) == 0 else { return }
            let timer = connection.eventLoop.scheduleTask(in: TimeAmount(configuration.timeout.statement)) {
                connection.close().whenComplete { _ in }
            }
            defer { timer.cancel() }
            do {
                let rows = try await connection.query("SELECT pg_backend_pid()", logger: logger)
                for try await process in rows.decode(Int32.self) {
                    closing.backend.store(process, ordering: .releasing)
                }
            } catch {}
        }

        private func stop(_ core: PostgreSQL.Connection.Core) async {
            guard core.isAsking else { return }
            let process = core.closing.backend.load(ordering: .acquiring)
            if process != 0 {
                do {
                    let connection = try await PostgresConnection.connect(
                        on: MultiThreadedEventLoopGroup.singleton.any(),
                        configuration: try configuration.connection(),
                        id: 0,
                        logger: logger
                    )
                    _ = try await connection.query("SELECT pg_cancel_backend(\(process))", logger: logger).collect()
                    do { try await connection.close() } catch {}
                } catch {}
            }
            let clock = ContinuousClock()
            let deadline = clock.now + .seconds(1)
            while core.isAsking, clock.now < deadline {
                do { try await clock.sleep(for: .milliseconds(10)) } catch { break }
            }
            if core.isAsking { core.abandon() }
        }
    }

    extension PostgreSQL.Database.Engine {
        func connectFailure() async -> PostgreSQL.Error? {
            do throws(PostgreSQL.Error) {
                try await probe()
                return nil
            } catch {
                return error
            }
        }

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
