#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Cardinal

    extension SQL.Statement {
        /// A cursor over the rows of this statement on `connection`, fetched `batch` rows at a time.
        @_lifetime(borrow connection)
        public func cursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<QueryValue.QueryOutput> where QueryValue: SQL.Query.Representable {
            try connection.cursor(query, batch: batch) { decoder throws(SQL.Query.Decoding.Error) in
                try QueryValue(decoder: &decoder).queryOutput
            }
        }

        /// A cursor over the rows of this statement on `connection`, fetched `batch` rows at a time.
        @_lifetime(borrow connection)
        public func cursor<each Value: SQL.Query.Representable>(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<(repeat (each Value).QueryOutput)>
        where QueryValue == (repeat each Value) {
            try connection.cursor(query, batch: batch) { decoder throws(SQL.Query.Decoding.Error) in
                try decoder.decode(columns: (repeat each Value).self)
            }
        }

        @available(*, deprecated, message: "rewrite: cursor($0, batch: Cardinal(UInt($1)))")
        @_lifetime(borrow connection)
        public func fetchCursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Int
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<QueryValue.QueryOutput> where QueryValue: SQL.QueryRepresentable {
            try cursor(connection, batch: Cardinal(UInt(batch)))
        }

        @available(*, deprecated, message: "rewrite: cursor($0, batch: Cardinal(UInt($1)))")
        @_lifetime(borrow connection)
        public func fetchCursor<each Value: SQL.QueryRepresentable>(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Int
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<(repeat (each Value).QueryOutput)>
        where QueryValue == (repeat each Value) {
            try cursor(connection, batch: Cardinal(UInt(batch)))
        }
    }
#endif
