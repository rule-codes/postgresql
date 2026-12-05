#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Cardinal

    extension SQL.Table {
        /// A cursor over every row of the table on `connection`, fetched `batch` rows at a time.
        @_lifetime(borrow connection)
        public static func cursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<QueryOutput> {
            try all.cursor(connection, batch: batch)
        }

        @available(*, deprecated, message: "rewrite: cursor($0, batch: Cardinal(UInt($1)))")
        @_lifetime(borrow connection)
        public static func fetchCursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Int
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<QueryOutput> {
            try cursor(connection, batch: Cardinal(UInt(batch)))
        }
    }
#endif
