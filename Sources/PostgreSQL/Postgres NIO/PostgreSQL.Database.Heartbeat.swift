#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Logging
    internal import NIOCore
    internal import PostgresNIO

    extension PostgreSQL.Database {
        /// Asks a listening connection for an answer every `limit`, and closes it when none comes within `limit`.
        ///
        /// A listener's connection sends nothing while no notification comes, so a connection whose other end went
        /// silent would hold its listener for ever (#37). Closed, it ends the listener's notifications with an
        /// error that ``failure(_:on:)`` describes.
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
        /// Stops asking.
        func stop() {
            task.cancel()
        }

        /// What the listener on `channel` failed with, given what its connection reported.
        func failure(_ error: any Swift.Error, on channel: String) -> String {
            silent.isSet
                ? "the server did not answer in \(limit) while listening on \(channel): the connection was closed"
                : "\(error) while listening on \(channel)"
        }
    }
#endif
