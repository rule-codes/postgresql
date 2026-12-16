import SQL
import SQL_Macros

extension `Window Aggregate Tests` {
    enum Fixtures {
        @Table("scores")
        struct Score {
            let id: Int
            var playerID: Int
            var points: Int
        }

        @Table("stock_prices")
        struct Price {
            let id: Int
            var symbol: String
            var day: Int
            var price: Double
        }
    }
}
