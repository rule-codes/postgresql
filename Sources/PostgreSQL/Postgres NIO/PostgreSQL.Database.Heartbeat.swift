#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Logging
    internal import NIOCore
    internal import PostgresNIO

    extension PostgreSQL.Database {
        final class Heartbeat: Sendable {
            let limit: Duration
            private let task: Task<Void, Never>
            private let silent: Flag

            init(_ postgres: PostgresConnection, limit: Duration, logger: Logger) {
                let silent = Flag()
                self.limit = limit
                self.silent = silent
                self.task = Task {
                    while !Task.isCancelled {
                        do { try await ContinuousClock().sleep(for: limit) } catch { return }
                        let timer = postgres.eventLoop.scheduleTask(in: TimeAmount(limit)) {
                            silent.set()
                            postgres.close().whenComplete { _ in }
                        }
                        do {
                            _ = try await postgres.query("SELECT 1", logger: logger).get()
                        } catch {
                            timer.cancel()
                            return
                        }
                        timer.cancel()
                    }
                }
            }

        }
    }

    extension PostgreSQL.Database.Heartbeat {
        func stop() {
            task.cancel()
        }

        func failure(_ error: any Swift.Error, on channel: String) -> String {
            silent.isSet
                ? "the server did not answer in \(limit) while listening on \(channel): the connection was closed"
                : "\(error) while listening on \(channel)"
        }
    }
#endif
