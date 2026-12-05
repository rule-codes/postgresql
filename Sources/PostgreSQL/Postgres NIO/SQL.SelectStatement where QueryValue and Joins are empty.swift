#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Cardinal

    extension SQL.SelectStatement where QueryValue == (), Joins == () {
        /// A cursor over the rows of this statement on `connection`, fetched `batch` rows at a time.
        @_lifetime(borrow connection)
        public func cursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<From.QueryOutput> {
            try connection.cursor(query, batch: batch) { decoder throws(SQL.QueryDecodingError) in
                try From(decoder: &decoder).queryOutput
            }
        }

        @available(*, deprecated, message: "rewrite: cursor($0, batch: Cardinal(UInt($1)))")
        @_lifetime(borrow connection)
        public func fetchCursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Int
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<From.QueryOutput> {
            try cursor(connection, batch: Cardinal(UInt(batch)))
        }
    }
#endif
