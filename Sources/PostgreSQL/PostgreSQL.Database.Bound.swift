#if Socket && !os(Windows)
    public import Cardinal
    public import SQL
    public import PostgreSQL_SQL

    extension PostgreSQL.Database {
        public struct Bound: Sendable, Hashable {
            public var rows: Cardinal
            public var duration: Duration

            public init(rows: Cardinal = 1000, duration: Duration = .milliseconds(500)) {
                self.rows = rows
                self.duration = duration
            }
        }
    }

    extension PostgreSQL.Database.Bound {
        public func exceeded(by observation: SQL.Observation) -> Bool {
            observation.rows > rows || observation.duration > duration
        }

        public func line(_ observation: SQL.Observation) -> String {
            if let failure = observation.failure {
                return "postgresql: a statement failed with \(observation.rows) rows in \(observation.duration): \(observation.statement): \(failure)"
            }
            return "postgresql: a statement over its bound of \(rows) rows and \(duration) gave \(observation.rows) rows in \(observation.duration): \(observation.statement)"
        }
    }

    extension PostgreSQL.Database {
        public func log(over bound: Bound, to write: @escaping @Sendable (String) -> Void) -> SQL.Observation.Subscription {
            observe(statements: { observation in
                if observation.failure != nil || bound.exceeded(by: observation) { write(bound.line(observation)) }
            })
        }
    }
#endif
