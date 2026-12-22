#if Socket && !os(Windows)
    internal import ISO_9075_Call_Level_Interface
    public import PostgreSQL_SQL

    extension PostgreSQL.Database {
        public enum Transaction: Sendable, Hashable {
            case opened
            case omitted
        }
    }

    extension PostgreSQL.Database.Transaction {
        var begin: ISO.`9075`.Fragment? {
            switch self {
            case .opened: "BEGIN"
            case .omitted: nil
            }
        }

        var end: ISO.`9075`.Fragment? {
            switch self {
            case .opened: "COMMIT"
            case .omitted: nil
            }
        }
    }
#endif
