#if PostgresNIO && !os(Windows)
    internal import ISO_9075_Call_Level_Interface

    extension PostgreSQL.Database {
        /// Whether a write runs inside a transaction that the database opens for it.
        public enum Transaction: Sendable, Hashable {
            /// The database opens a transaction around the body: it commits when the body returns and rolls back when
            /// it throws.
            case opened
            /// The body runs outside of any transaction: what it executes commits statement by statement, unless it
            /// opens a transaction itself.
            case omitted
        }
    }

    extension PostgreSQL.Database.Transaction {
        /// The statement that opens the transaction, or `nil` when there is none.
        var begin: ISO.`9075`.Fragment? {
            switch self {
            case .opened: "BEGIN"
            case .omitted: nil
            }
        }

        /// The statement that commits the transaction, or `nil` when there is none.
        var end: ISO.`9075`.Fragment? {
            switch self {
            case .opened: "COMMIT"
            case .omitted: nil
            }
        }
    }
#endif
