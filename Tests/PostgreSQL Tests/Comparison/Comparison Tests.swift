import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Comparison Tests` {}

extension `Comparison Tests` {
    @Suite struct `Comparison functions` {
        let item = Fixtures.Item.columns

        @Test func `greatest renders every argument`() throws {
            let rendering = try PostgreSQL().render(
                PostgreSQL.Comparison.greatest(item.price, item.comparePrice).fragment
            )
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"greatest("price_items"."price", "price_items"."comparePrice")"#,
                        values: []
                    )
            )
        }

        @Test func `least binds a value argument`() throws {
            let rendering = try PostgreSQL().render(
                PostgreSQL.Comparison.least(item.price, 100.0, item.comparePrice).fragment
            )
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"least("price_items"."price", $1, "price_items"."comparePrice")"#,
                        values: [.double(100.0)]
                    )
            )
        }

        @Test func `null counting accepts mixed types`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.Comparison.count(nulls: item.note, item.code).fragment).sql
                    == #"num_nulls("price_items"."note", "price_items"."code")"#
            )
            #expect(
                try PostgreSQL().render(PostgreSQL.Comparison.count(values: item.note, item.code, item.price).fragment).sql
                    == #"num_nonnulls("price_items"."note", "price_items"."code", "price_items"."price")"#
            )
        }
    }
}
