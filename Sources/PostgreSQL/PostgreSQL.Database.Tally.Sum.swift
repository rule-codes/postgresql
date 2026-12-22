#if Socket && !os(Windows)
    public import Cardinal
    internal import SQL
    public import PostgreSQL_SQL

    extension PostgreSQL.Database.Tally {
        public struct Sum: Sendable, Hashable {
            public let statement: String
            public private(set) var count: Cardinal = 0
            public private(set) var failures: Cardinal = 0
            public private(set) var rows: Cardinal = 0
            public private(set) var total: Duration = .zero
            public private(set) var longest: Duration = .zero

            init(statement: String) {
                self.statement = statement
            }
        }
    }

    extension PostgreSQL.Database.Tally.Sum {
        mutating func add(_ observation: SQL.Observation) {
            count += 1
            if observation.failure != nil { failures += 1 }
            rows += observation.rows
            total += observation.duration
            longest = max(longest, observation.duration)
        }
    }
#endif
