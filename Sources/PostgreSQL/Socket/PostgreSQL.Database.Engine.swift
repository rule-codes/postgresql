#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Cardinal
    internal import Pool
    internal import Pool_Bounded
    internal import SQL
    internal import Socket
    internal import Socket_Event
    internal import Synchronization

    extension PostgreSQL.Database {
        package final class Engine: Sendable {
            let configuration: PostgreSQL.Configuration
            let workers: Workers
            let pool: Pool.Bounded<PostgreSQL.Session?>
            let size: Int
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
                let size = max(1, Int(clamping: configuration.poolSize))
                self.size = size
                self.workers = Workers(count: size)
                let capacity: Pool.Capacity
                do throws(Pool.Error) {
                    capacity = try Pool.Capacity(Cardinal(UInt(size)))
                } catch {
                    preconditionFailure("a size of at least one is a capacity")
                }
                self.pool = Pool.Bounded(
                    capacity: capacity,
                    create: { () async throws(Pool.Lifecycle.Error) -> sending PostgreSQL.Session? in nil },
                    destroy: { session in await session?.close() }
                )
            }

            deinit {
                pool.shutdown.begin()
            }
        }
    }

    extension PostgreSQL.Database.Engine {
        func close() async {
            guard !closed.exchange(true, ordering: .acquiringAndReleasing) else { return }
            await pool.shutdown.begin().value
        }
    }
#endif
