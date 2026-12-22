#if Socket && !os(Windows)
    public import PostgreSQL
    public import PostgreSQL_SQL
    public import SQL
    public import SQL_Migrations

    extension PostgreSQL.Schemas {
        public struct Member: Sendable {
            public var name: String
            public var migrator: SQL.Migrator<PostgreSQL.Database>

            public init(_ name: String, _ migrator: SQL.Migrator<PostgreSQL.Database>) {
                self.name = name
                self.migrator = migrator
            }
        }
    }
#endif
