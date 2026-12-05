#if Tagged
    public import SQL
    public import Tagged

    extension Tagged: PostgreSQL.Declarable
    where Tag: ~Copyable & ~Escapable, Underlying: PostgreSQL.Declarable {
        public static var declaration: PostgreSQL.Declaration { Underlying.declaration }
    }
#endif
