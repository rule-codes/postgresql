#if Tagged
    public import SQL
    public import Tagged

    extension Tagged: PostgreSQL.DataType
    where Tag: ~Copyable & ~Escapable, Underlying: PostgreSQL.DataType {
        public static var declaration: PostgreSQL.Declaration { Underlying.declaration }
    }
#endif
