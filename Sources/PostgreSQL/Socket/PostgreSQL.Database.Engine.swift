#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Cardinal
    internal import SQL
    internal import Socket
    internal import Socket_Event
    internal import Synchronization

    extension PostgreSQL.Database {
        package final class Engine: Sendable {
            let configuration: PostgreSQL.Configuration
            let workers: Workers
            let pool: Pool
            let io: IO<Socket.Capabilities>
            let closed = Atomic<Bool>(false)
            let clock: any _Concurrency.Clock<Duration>
            let observers: SQL.Observation.Observers
            let observing: SQL.Observation.Subscription?

            init(
                configuration: PostgreSQL.Configuration,
                clock: some _Concurrency.Clock<Duration>,
                observer: (@Sendable (SQL.Observation) -> Void)?
            ) throws(PostgreSQL.Error) {
                if configuration.socket == nil {
                    try configuration.requireNamedHostForVerifiedTLS()
                    if configuration.tls.mode == .verified, !configuration.tls.rootCertificates.isEmpty {
                        _ = try configuration.tls.verification()
                    }
                }
                do {
                    self.io = try IO.platform()
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "the platform's I/O did not start: \(error)")
                }
                self.configuration = configuration
                self.clock = clock
                let observers = SQL.Observation.Observers(clock: clock)
                self.observers = observers
                self.observing = observer.map { observers.observe($0) }
                self.workers = Workers(count: max(1, Int(clamping: configuration.poolSize)))
                self.pool = Pool(size: Int(clamping: configuration.poolSize))
            }

            deinit {
                for session in pool.drain() { Task { await session.close() } }
            }
        }
    }

    extension PostgreSQL.Database.Engine {
        func close() async {
            guard !closed.exchange(true, ordering: .acquiringAndReleasing) else { return }
            await pool.close()
        }
    }
#endif
