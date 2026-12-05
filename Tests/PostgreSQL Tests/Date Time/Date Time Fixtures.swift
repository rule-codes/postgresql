import SQL
import SQL_Macros
import Time

extension `Time Tests` {
    enum Fixtures {
        @Table("events")
        struct Event {
            let id: Int
            let title: String
            let timestamp: Time.Instant
        }
    }
}
