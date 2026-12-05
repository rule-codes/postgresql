import SQL
import SQL_Macros

extension `Subquery Tests` {
    enum Fixtures {
        @Table("shop_products")
        struct Product {
            let id: Int
            var name: String
            var price: Double
        }

        @Table("featured_products")
        struct Featured {
            let id: Int
            var productID: Int
        }
    }
}
