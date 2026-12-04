#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    package import PostgresNIO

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
        }
    }

    extension PostgreSQL.Notification.Stream.Iterator {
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
#endif
