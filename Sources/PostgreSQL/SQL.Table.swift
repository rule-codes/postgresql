#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_3
    public import SQL
    public import Cardinal

    extension SQL.Table {
        @_lifetime(borrow connection)
        public static func cursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.`3`.Error) -> PostgreSQL.Cursor<QueryOutput> {
            try all.cursor(connection, batch: batch)
        }
    }
#endif
