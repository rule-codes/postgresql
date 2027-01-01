#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import PostgreSQL

    extension PostgreSQL.Connection {
        public func failing<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(PostgreSQL.Error) -> Value {
            do throws(ISO.`9075`.`3`.Error) {
                return try body(self)
            } catch {
                throw failure(of: error)
            }
        }
    }
#endif
