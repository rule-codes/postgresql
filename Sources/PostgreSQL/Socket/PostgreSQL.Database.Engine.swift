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
            let workers = Workers()
            let pool: Pool.Bounded<PostgreSQL.Session?>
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
                let capacity = try Self.capacity(configuration.poolSize)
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
        static let most: Cardinal = 262_143

        private static func capacity(_ size: Cardinal) throws(PostgreSQL.Error) -> Pool.Capacity {
            do throws(Pool.Error) {
                guard size <= most else { throw .capacity(size) }
                return try Pool.Capacity(size)
            } catch {
                throw PostgreSQL.Error(kind: .connect, message: "a pool holds 1 to \(most) connections, not \(size)")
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
