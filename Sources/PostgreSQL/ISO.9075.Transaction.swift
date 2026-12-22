#if Socket && !os(Windows)
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL

    extension ISO.`9075`.Transaction {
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
