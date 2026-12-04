import SQL
import SQL_Macros

extension `Trigger Tests` {
    enum Fixtures {
        @Table("orders")
        struct Order: Codable, Equatable {
            let id: Int
            var status: String
            var total: Double
        }
    }
}
