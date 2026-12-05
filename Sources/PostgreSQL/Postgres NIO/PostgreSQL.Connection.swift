#if PostgresNIO && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_Call_Level_Interface
    public import Cardinal
    public import SQL
    internal import Logging
    internal import NIOCore
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL {
        /// One open connection, lent to the body of a ``PostgreSQL/Database`` read or write for as long as the body
        /// runs: what every typed statement executes against.
        ///
        /// A connection is neither copyable nor escapable. A body cannot return it, store it, or capture it in a task
        /// or an escaping closure, so no statement runs on it after it went back to the pool.
        public struct Connection: ISO.`9075`.Connection, ~Copyable, ~Escapable {
            let core: Core

            @_lifetime(borrow core)
            init(_ core: borrowing Core) {
                self.core = copy core
            }
        }
    }

    extension PostgreSQL.Connection {
        public var dialect: PostgreSQL { PostgreSQL() }

        public func execute(_ statement: ISO.`9075`.Rendering) throws(ISO.`9075`.Error) -> Int {
            statement.sql.isEmpty ? 0 : try core.result(statement).metadata.rows ?? 0
        }

        public func fetchAll<Value>(
            _ statement: ISO.`9075`.Rendering,
            decode: (PostgreSQL.Row) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> [Value] {
            statement.sql.isEmpty
                ? []
                : try core.result(statement).rows.map { row throws(ISO.`9075`.Error) in try decode(PostgreSQL.Row(row)) }
        }
    }

    @available(*, unavailable)
    extension PostgreSQL.Connection: Sendable {}

    extension PostgreSQL.Connection {
        public func savepoint<Value>(
            _ name: String,
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            let savepoint = ISO.`9075`.Identifier(name)
            _ = try execute("SAVEPOINT \(savepoint)")
            do {
                let value = try body(self)
                _ = try execute("RELEASE SAVEPOINT \(savepoint)")
                return value
            } catch {
                do {
                    _ = try execute("ROLLBACK TO SAVEPOINT \(savepoint)")
                } catch let rollback {
                    throw .transaction("\(error); rolling back to savepoint \(name) failed: \(rollback)")
                }
                throw error
            }
        }

        public func savepoint<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            try savepoint("savepoint_\(PostgreSQL.Connection.names.add(1, ordering: .relaxed).newValue)", body)
        }

        @available(*, deprecated, renamed: "savepoint(_:_:)")
        public func withSavepoint<Value>(
            _ name: String,
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            try savepoint(name, body)
        }

        @available(*, deprecated, renamed: "savepoint(_:)")
        public func withSavepoint<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> Value
        ) throws(ISO.`9075`.Error) -> Value {
            try savepoint(body)
        }

        static let names = Atomic<Int>(0)
    }

    extension PostgreSQL.Connection {
        /// A cursor over the rows of `statement`, fetched `batch` rows at a time and decoded with `decoding`.
        @_lifetime(borrow self)
        public func cursor<Value>(
            _ statement: ISO.`9075`.Fragment,
            batch: Cardinal,
            decoding: @escaping (inout SQL.Query.Decoding.Row<PostgreSQL.Row>) throws(SQL.Query.Decoding.Error) -> Value
        ) throws(ISO.`9075`.Error) -> PostgreSQL.Cursor<Value> {
            try PostgreSQL.Cursor(statement, on: self, batch: Int(clamping: batch), decode: decoding)
        }
    }
#endif
