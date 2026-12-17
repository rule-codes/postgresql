#if Socket && !PostgresNIO && !os(Windows)
    internal import Cardinal
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import SQL

    extension PostgreSQL.Connection {
        package struct Observing: Sendable {
            let observer: @Sendable (SQL.Observation) -> Void
            let stopwatch: @Sendable () -> @Sendable () -> Duration

            init<Timer: Clock<Duration>>(observer: @escaping @Sendable (SQL.Observation) -> Void, clock: Timer) {
                self.observer = observer
                self.stopwatch = {
                    let start = clock.now
                    return { start.duration(to: clock.now) }
                }
            }
        }
    }

    extension PostgreSQL.Connection.Observing {
        func observe(
            _ statement: Swift.String,
            _ answer: () throws(ISO.`9075`.Error) -> PostgreSQL.Link.Outcome
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Link.Outcome {
            let elapsed = stopwatch()
            let result: PostgreSQL.Link.Outcome
            do throws(ISO.`9075`.Error) {
                result = try answer()
            } catch {
                observer(SQL.Observation(statement: statement, rows: 0, duration: elapsed(), failure: "\(error)"))
                throw error
            }
            let rows = Cardinal(UInt(clamping: result.count ?? 0))
            observer(SQL.Observation(statement: statement, rows: rows, duration: elapsed()))
            return result
        }
    }
#endif
