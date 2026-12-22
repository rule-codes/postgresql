#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import SQL
    internal import Synchronization

    extension PostgreSQL.Database.Engine {
        struct Lease: Sendable {
            let session: PostgreSQL.Session
            let pool: PostgreSQL.Database.Pool
            let idle: Bool
        }
    }

    extension PostgreSQL.Database.Engine.Lease {
        func release() async {
            await pool.release(session)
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
            let timeout = configuration.timeout.acquire
            let waited = Self.stopwatch(clock)
            let handoff = await pool.take(within: timeout, clock: clock)
            if !waits.isEmpty { waits.emit(SQL.Observation(statement: "", rows: 0, duration: waited())) }
            switch handoff {
            case .session(let session): return Lease(session: session, pool: pool, idle: true)

            case .slot:
                do throws(PostgreSQL.Error) {
                    return Lease(session: try await open(), pool: pool, idle: false)
                } catch {
                    await pool.release(nil)
                    throw error
                }

            case .expired: throw PostgreSQL.Error(kind: .timeout, message: "no connection came free in \(timeout)")
            case .cancelled: throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
            case .closed: throw PostgreSQL.Error(kind: .closed, message: "the database is closed")
            }
        }

        private static func stopwatch(_ clock: some _Concurrency.Clock<Duration>) -> () -> Duration {
            let start = clock.now
            return { start.duration(to: clock.now) }
        }

        func open() async throws(PostgreSQL.Error) -> PostgreSQL.Session {
            let (configuration, io) = (configuration, io)
            let limit = configuration.timeout.connect
            let outcome = await withTaskGroup(of: Result<PostgreSQL.Session, PostgreSQL.Error>?.self) { group in
                group.addTask {
                    do throws(PostgreSQL.Error) {
                        return .success(PostgreSQL.Session(try await PostgreSQL.Link.open(configuration, io: io)))
                    } catch {
                        return .failure(error)
                    }
                }
                group.addTask {
                    do { try await ContinuousClock().sleep(for: limit) } catch { return nil }
                    return .failure(PostgreSQL.Error(kind: .timeout, message: "connecting took longer than \(limit)"))
                }
                var first: Result<PostgreSQL.Session, PostgreSQL.Error>?
                while let next = await group.next() {
                    guard let next else { continue }
                    if first == nil {
                        first = next
                        group.cancelAll()
                    } else if case .success(let late) = next {
                        await late.close()
                    }
                }
                return first
            }
            guard let outcome else { throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled") }
            return try outcome.get()
        }
    }
#endif
