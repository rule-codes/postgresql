#if Socket && !os(Windows)
    public import ISO_9075_2
    public import ISO_9075_3
    public import PostgreSQL
    public import PostgreSQL_SQL
    public import SQL
    public import SQL_Migrations

    extension PostgreSQL.Database {
        public func opening(_ schema: ISO.`9075`.`2`.Identifier, _ migrator: SQL.Migrator<PostgreSQL.Database>) async throws(ISO.`9075`.`3`.Error) -> PostgreSQL.Database {
            let confined = confined(to: schema)
            try await confined.write { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute("SELECT pg_advisory_xact_lock(hashtextextended('PostgreSQL.Schemas.install', 0))")
                _ = try connection.execute("CREATE SCHEMA IF NOT EXISTS \(quote: schema.name)")
                try migrator.migrate(in: connection)
            }
            return confined
        }
    }
#endif
