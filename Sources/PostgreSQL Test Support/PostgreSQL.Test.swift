#if PostgresNIO && !os(Windows)
    public import PostgreSQL

    extension PostgreSQL {
        /// What tests against a real server use: a database of its own for each test, in ``Database``.
        public enum Test {}
    }
#endif
