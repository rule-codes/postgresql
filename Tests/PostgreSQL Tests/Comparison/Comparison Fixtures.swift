import SQL
import SQL_Macros

extension `Comparison Tests` {
    enum Fixtures {
        @Table("price_items")
        struct Item {
            let id: Int
            var price: Double
            var comparePrice: Double
            var note: String?
            var code: Int?
        }
    }
}
