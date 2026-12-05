#if PostgresNIO && !os(Windows)
    import PostgreSQL_SQL
    internal import Logging
    internal import Synchronization

    extension PostgreSQL.Database {
        /// The engine's logger: it drops everything, but tells ``Attempts`` of every failed connection attempt.
        struct Listener: LogHandler {
            let attempts: Attempts
            var metadata: Logger.Metadata = [:]
            var logLevel: Logger.Level = .info
        }
    }

    extension PostgreSQL.Database.Listener {
        subscript(metadataKey key: String) -> Logger.Metadata.Value? {
            get { metadata[key] }
            set { metadata[key] = newValue }
        }

        func log(event: LogEvent) {
            if event.message.description == "Connection creation failed" {
                attempts.failed()
            }
        }
    }
#endif
