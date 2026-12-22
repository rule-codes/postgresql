#if Socket && !os(Windows)
    internal import PostgreSQL
    public import PostgreSQL_SQL

    extension PostgreSQL {
        public enum Test {}
    }
#endif
