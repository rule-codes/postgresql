import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Time

extension `Series Tests` {
    enum Fixtures {
        @Table("posts")
        struct Post {
            let id: Int
            var title: String
            @Column(as: PostgreSQL.Array<String>.self)
            var tags: [String]
        }

        @Table("events")
        struct Event {
            let id: Int
            var startsAt: Time.Instant
            var endsAt: Time.Instant
        }
    }
}
