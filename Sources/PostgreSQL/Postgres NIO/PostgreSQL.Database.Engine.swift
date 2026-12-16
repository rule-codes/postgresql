#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Cardinal
    internal import Logging
    internal import NIOCore
    internal import NIOPosix
    package import PostgresNIO
    internal import SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        package final class Engine: Sendable {
            let configuration: PostgreSQL.Configuration
            package let client: PostgresClient
            let workers: Workers
            let logger: Logger
            let runner: Task<Void, Never>
            let closed = Atomic<Bool>(false)
            let attempts: Attempts
            let closings = PostgreSQL.Database.Closings()
            let clock: any Clock<Duration>
            let observing: PostgreSQL.Connection.Observing?

            init(
                configuration: PostgreSQL.Configuration,
                clock: some Clock<Duration>,
                observer: (@Sendable (SQL.Observation) -> Void)?,
                client: PostgresClient.Configuration
            ) {
                let attempts = Attempts()
                let logger = Logger(label: "PostgreSQL", factory: { _ in Listener(attempts: attempts) })
                let client = PostgresClient(
                    configuration: client,
                    eventLoopGroup: MultiThreadedEventLoopGroup.singleton,
                    backgroundLogger: logger
                )
                self.attempts = attempts
                self.configuration = configuration
                self.client = client
                self.logger = logger
                self.clock = clock
                self.observing = observer.map { PostgreSQL.Connection.Observing(observer: $0, clock: clock) }
                self.workers = Workers(count: max(1, Int(clamping: configuration.poolSize)))
                self.runner = Task { await client.run() }
            }

            deinit {
                runner.cancel()
            }
        }
    }

    extension PostgreSQL.Database.Engine {
        func close() async {
            guard !closed.exchange(true, ordering: .acquiringAndReleasing) else { return }
            runner.cancel()
            await runner.value
        }
    }
#endif
