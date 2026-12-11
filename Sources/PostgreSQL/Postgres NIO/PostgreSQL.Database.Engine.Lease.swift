#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Database.Engine {
        struct Lease: Sendable {
            let connection: PostgresConnection
            let released: PostgreSQL.Database.Signal
            let watcher: Task<Void, Never>
            let timer: Task<Void, Never>
        }
    }

    extension PostgreSQL.Database.Engine.Lease {
        func release() {
            released.fire()
            watcher.cancel()
            timer.cancel()
        }
    }

    extension PostgreSQL.Database.Engine {
        nonisolated(nonsending) func lease() async throws(PostgreSQL.Error) -> Lease {
            guard !closed.load(ordering: .acquiring) else {
                throw PostgreSQL.Error(kind: .closed, message: "the database is closed")
            }
            guard !Task.isCancelled else {
                throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
            }
            let (connections, source) = AsyncThrowingStream<PostgresConnection, any Swift.Error>.makeStream()
            let released = PostgreSQL.Database.Signal()
            let acquired = PostgreSQL.Database.Flag()
            let timeout = configuration.timeout.acquire
            let (client, clock, attempts) = (client, clock, attempts)

            let failures = attempts.failures

            let holder = Task {
                do throws(PostgreSQL.Error) {
                    try await Self.hold(client, acquired: acquired, source: source, released: released)
                    source.finish()
                } catch {
                    source.finish(throwing: error)
                }
            }
            let watcher = Task {
                var seen = failures
                while !Task.isCancelled {
                    await attempts.failure(after: seen)
                    if Task.isCancelled || acquired.isSet { return }
                    seen = attempts.failures
                    if let failure = await self.connectFailure() {
                        source.finish(throwing: failure)
                        return
                    }
                }
            }
            let timer = Task {
                do { try await clock.sleep(for: timeout) } catch { return }
                if !acquired.isSet {
                    source.finish(throwing: PostgreSQL.Error(kind: .timeout, message: "no connection came free in \(timeout)"))
                }
            }
            var iterator = connections.makeAsyncIterator()
            let abandon = {
                holder.cancel()
                released.fire()
                watcher.cancel()
                timer.cancel()
            }
            let leased: PostgresConnection?
            do {
                leased = try await iterator.next()
            } catch {
                throw Self.abandoned(abandon, error)
            }
            guard let leased else {
                abandon()
                throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
            }
            return Lease(connection: leased, released: released, watcher: watcher, timer: timer)
        }

        private static func hold(
            _ client: PostgresClient,
            acquired: PostgreSQL.Database.Flag,
            source: AsyncThrowingStream<PostgresConnection, any Swift.Error>.Continuation,
            released: PostgreSQL.Database.Signal
        ) async throws(PostgreSQL.Error) {
            do {
                try await client.withConnection { postgres in
                    acquired.set()
                    source.yield(postgres)
                    await released.wait()
                }
            } catch {
                throw PostgreSQL.Error.translated(error)
            }
        }

        private static func abandoned(_ abandon: () -> Void, _ error: any Swift.Error) -> PostgreSQL.Error {
            abandon()
            return PostgreSQL.Error.translated(error)
        }
    }
#endif
