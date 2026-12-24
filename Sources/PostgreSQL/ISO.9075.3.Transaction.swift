#if Socket && !os(Windows)
    internal import ISO_9075_3
    internal import PostgreSQL_SQL

    extension ISO.`9075`.`3`.Transaction {
        var begin: ISO.`9075`.`2`.Fragment? {
            switch self {
            case .opened: "BEGIN"
            case .omitted: nil
            }
        }

        var end: ISO.`9075`.`2`.Fragment? {
            switch self {
            case .opened: "COMMIT"
            case .omitted: nil
            }
        }
    }
#endif
