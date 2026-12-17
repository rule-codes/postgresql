#if (PostgresNIO || Socket) && !os(Windows)
    public import PostgreSQL

    extension PostgreSQL {
        public enum Test {}
    }
#endif
