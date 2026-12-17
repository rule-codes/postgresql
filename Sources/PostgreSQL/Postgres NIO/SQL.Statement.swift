#if (PostgresNIO || Socket) && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Cardinal

    extension SQL.Statement {
        @_lifetime(borrow connection)
        public func cursor(
            _ connection: borrowing PostgreSQL.Connection,
            batch: Cardinal
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<QueryValue.QueryOutput> where QueryValue: SQL.Query.Representable {
            try connection.cursor(query, batch: batch) { decoder throws(SQL.Query.Decoding.Error) in
                try QueryValue(decoder: &decoder).queryOutput
            }
        }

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
    }
#endif
