import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Window Tests` {
    let price = Fixtures.Price.columns

    @Test func `a dialect aggregate runs over a window`() throws {
        let rendering = try PostgreSQL().render(
            price.price.stddev().over { $0.partition(by: price.symbol) }.fragment
        )
        #expect(rendering.sql == #"stddev("stock_prices"."price") OVER (PARTITION BY "stock_prices"."symbol")"#)
    }

    @Test func `an unspecified window is empty`() throws {
        let rendering = try PostgreSQL().render(price.price.variance().over().fragment)
        #expect(rendering.sql == #"variance("stock_prices"."price") OVER ()"#)
    }
}
