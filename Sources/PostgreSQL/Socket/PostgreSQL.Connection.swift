#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_3
    public import Cardinal
    public import SQL
    internal import Synchronization

    extension PostgreSQL {
        public struct Connection: ISO.`9075`.`3`.Connection, ~Copyable, ~Escapable {
            let core: Core

            @_lifetime(borrow core)
            init(_ core: borrowing Core) {
                self.core = copy core
            }
        }
    }

    extension PostgreSQL.Connection {
        public var dialect: PostgreSQL { PostgreSQL() }

        // swift-linter:disable:next int public parameter
        // REASON: the witness of ISO.`9075`.`3`.Connection's execute(_:), whose requirement returns an Int.
        public func execute(_ statement: ISO.`9075`.`2`.Rendering) throws(ISO.`9075`.`3`.Error) -> Cardinal {
            guard !statement.sql.isEmpty, let count = try core.result(statement).count else { return .zero }
            return Cardinal(UInt(count))
        }

        // swift-linter:disable:next compound identifier
        // REASON: the witness of ISO.`9075`.`3`.Connection's fetchAll(_:decode:), a requirement of iso-9075.
        public func fetchAll<Value>(
            _ statement: ISO.`9075`.`2`.Rendering,
            decode: (PostgreSQL.Row) throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(ISO.`9075`.`3`.Error) -> [Value] {
            guard !statement.sql.isEmpty else { return [] }
            let outcome = try core.result(statement)
            return try outcome.rows.map { values throws(ISO.`9075`.`3`.Error) in
                try decode(PostgreSQL.Row(fields: outcome.columns, values: values))
            }
        }
    }

    @available(*, unavailable)
    extension PostgreSQL.Connection: Sendable {}

    extension PostgreSQL.Connection {
        public func savepoint<Value>(
            _ name: Swift.String,
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(ISO.`9075`.`3`.Error) -> Value {
            let savepoint = ISO.`9075`.`2`.Identifier(name)
            _ = try execute("SAVEPOINT \(savepoint)")
            do throws(ISO.`9075`.`3`.Error) {
                let value = try body(self)
                _ = try execute("RELEASE SAVEPOINT \(savepoint)")
                return value
            } catch {
                do throws(ISO.`9075`.`3`.Error) {
                    _ = try execute("ROLLBACK TO SAVEPOINT \(savepoint)")
                } catch let rollback {
                    throw .transaction("\(error); rolling back to savepoint \(name) failed: \(rollback)")
                }
                throw error
            }
        }

        public func savepoint<Value>(
            _ body: (borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(ISO.`9075`.`3`.Error) -> Value {
            try savepoint("savepoint_\(PostgreSQL.Connection.names.add(1, ordering: .relaxed).newValue)", body)
        }

        static let names = Atomic<Int>(0)
    }

    extension PostgreSQL.Connection {
        @_lifetime(borrow self)
        public func cursor<Value>(
            _ statement: ISO.`9075`.`2`.Fragment,
            batch: Cardinal,
            decoding: @escaping (inout SQL.Query.Decoding.Row<PostgreSQL.Row>) throws(SQL.Query.Decoding.Error) -> Value
        ) throws(ISO.`9075`.`3`.Error) -> PostgreSQL.Cursor<Value> {
            try PostgreSQL.Cursor(statement, on: self, batch: Int(clamping: batch), decode: decoding)
        }
    }
#endif
