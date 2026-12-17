#if Socket && !PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface

    extension PostgreSQL.Notification.Stream {
        public struct Iterator: AsyncIteratorProtocol {
            var payloads: AsyncStream<Result<Swift.String, PostgreSQL.Error>>.Iterator
            let channel: PostgreSQL.Notification.Channel<Payload>
            let heartbeat: PostgreSQL.Database.Heartbeat

            init(
                _ payloads: AsyncStream<Result<Swift.String, PostgreSQL.Error>>.Iterator,
                channel: PostgreSQL.Notification.Channel<Payload>,
                heartbeat: PostgreSQL.Database.Heartbeat
            ) {
                self.payloads = payloads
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
            switch await payloads.next(isolation: actor) {
            case nil: return nil
            case .success(let payload): return try channel.decode(payload)
            case .failure(let error): throw .connection(heartbeat.failure(error, on: channel.name))
            }
        }
    }
#endif
