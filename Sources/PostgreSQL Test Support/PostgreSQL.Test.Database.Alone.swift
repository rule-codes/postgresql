#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import Testing

    extension PostgreSQL.Test.Database {
        public struct Alone: TestTrait {}
    }

    extension Trait where Self == PostgreSQL.Test.Database.Alone {
        public static var alone: Self { Self() }
    }
#endif
