#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    package import PostgresNIO

    extension PostgreSQL.Notification {
        public struct Stream<Payload>: AsyncSequence {
            let notifications: PostgresNotificationSequence
            let channel: Channel<Payload>
            let heartbeat: PostgreSQL.Database.Heartbeat

            init(
                _ notifications: PostgresNotificationSequence,
                channel: Channel<Payload>,
                heartbeat: PostgreSQL.Database.Heartbeat
            ) {
                self.notifications = notifications
                self.channel = channel
                self.heartbeat = heartbeat
            }

            public func makeAsyncIterator() -> Iterator {
                Iterator(notifications.makeAsyncIterator(), channel: channel, heartbeat: heartbeat)
            }
        }
    }

    extension PostgreSQL.Notification.Stream {
        public struct Iterator: AsyncIteratorProtocol {
            var notifications: PostgresNotificationSequence.AsyncIterator
            let channel: PostgreSQL.Notification.Channel<Payload>
            let heartbeat: PostgreSQL.Database.Heartbeat

            init(
                _ notifications: PostgresNotificationSequence.AsyncIterator,
                channel: PostgreSQL.Notification.Channel<Payload>,
                heartbeat: PostgreSQL.Database.Heartbeat
            ) {
                self.notifications = notifications
                self.channel = channel
                self.heartbeat = heartbeat
            }

            public mutating func next() async throws(ISO.`9075`.Error) -> Payload? {
                try await next(isolation: #isolation)
            }

            public mutating func next(isolation actor: isolated (any Actor)?) async throws(ISO.`9075`.Error) -> Payload? {
                let notification: PostgresNotification?
                do {
                    notification = try await notifications.next(isolation: actor)
                } catch {
                    throw .connection(heartbeat.failure(error, on: channel.name))
                }
                return try notification.map { notification throws(ISO.`9075`.Error) in try channel.decode(notification.payload) }
            }
        }
    }

    extension PostgreSQL.Database {
        /// Listens on `channel` on a connection of the pool for as long as `consume` runs.
        ///
        /// The connection is asked for an answer every ``PostgreSQL/Configuration/statementTimeout``: when none comes
        /// in that time, it is closed, and the stream throws, so the caller can listen again on a new connection.
        @concurrent
        public func listen<Payload, Value: Sendable>(
            on channel: PostgreSQL.Notification.Channel<Payload>,
            consume: (PostgreSQL.Notification.Stream<Payload>) async throws(ISO.`9075`.Error) -> Value
        ) async throws(ISO.`9075`.Error) -> Value {
            let lease: Engine.Lease
            do throws(PostgreSQL.Error) {
                lease = try await engine.lease()
            } catch {
                throw .connection("\(error) while listening on \(channel.name)")
            }
            defer { lease.release() }
            let heartbeat = Heartbeat(lease.connection, limit: configuration.timeout.statement, logger: engine.logger)
            defer { heartbeat.stop() }
            let result: Result<Value, ISO.`9075`.Error>
            do {
                result = try await lease.connection.listen(on: channel.name) { notifications in
                    do throws(ISO.`9075`.Error) {
                        let stream = PostgreSQL.Notification.Stream(notifications, channel: channel, heartbeat: heartbeat)
                        return .success(try await consume(stream))
                    } catch {
                        return .failure(error)
                    }
                }
            } catch {
                throw .connection(heartbeat.failure(error, on: channel.name))
            }
            return try result.get()
        }
    }
#endif
