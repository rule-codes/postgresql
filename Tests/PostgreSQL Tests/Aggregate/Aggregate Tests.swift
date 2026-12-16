import Cardinal
import Difference
import ISO_9075
import PostgreSQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Aggregate Tests` {}

extension `Aggregate Tests` {
    @Suite struct `Aggregate array_agg` {
        @Test func `array_agg aggregates the expression`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Customer.columns.name.array().queryFragment)
            #expect(rendering == ISO.`9075`.Rendering(sql: #"array_agg("customers"."name")"#, values: []))
        }

        @Test func `distinct and order render inside the call`() throws {
            let name = Fixtures.Customer.columns.name
            let rendering = try PostgreSQL().render(name.array(quantifier: .distinct, order: name.desc()).queryFragment)
            #expect(rendering.sql == #"array_agg(DISTINCT "customers"."name" ORDER BY "customers"."name" DESC)"#)
        }

        @Test func `a filter renders after the call`() throws {
            let columns = Fixtures.Purchase.columns
            let rendering = try PostgreSQL().render(columns.customerID.array(filter: columns.isPaid).queryFragment)
            #expect(rendering.sql == #"array_agg("purchases"."customerID") FILTER (WHERE "purchases"."isPaid")"#)
        }

        @Test func `a table selects the aggregate`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Customer.array { $0.name }.query)
            #expect(rendering.sql == "SELECT array_agg(\"customers\".\"name\")\nFROM \"customers\"")
            #expect(rendering.values == [])
        }

        @Test func `a table selects the filtered aggregate`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Purchase.array(of: { $0.customerID }, filter: { $0.isPaid }).query
            )
            #expect(rendering.sql.hasPrefix(#"SELECT array_agg("purchases"."customerID") FILTER (WHERE "purchases"."isPaid")"#))
        }

        @Test func `a where clause selects the aggregate`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Purchase.where { $0.isPaid }.array { $0.customerID }.query
            )
            #expect(rendering.sql.hasPrefix(#"SELECT array_agg("purchases"."customerID")"#))
            #expect(rendering.sql.contains(#"FROM "purchases""#))
            #expect(rendering.sql.contains("WHERE"))
        }
    }
}

extension `Aggregate Tests` {
    @Suite struct `Aggregate string_agg` {
        @Test func `string_agg binds the separator`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Customer.columns.name.joined(", ").queryFragment)
            #expect(rendering == ISO.`9075`.Rendering(sql: #"string_agg("customers"."name", $1)"#, values: [.text(", ")]))
        }

        @Test func `the separator defaults to a comma`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Customer.columns.name.joined().queryFragment)
            #expect(rendering.values == [.text(",")])
        }

        @Test func `distinct and order render inside the call`() throws {
            let name = Fixtures.Customer.columns.name
            let rendering = try PostgreSQL().render(name.joined(";", quantifier: .distinct, order: name.asc()).queryFragment)
            #expect(rendering.sql == #"string_agg(DISTINCT "customers"."name", $1 ORDER BY "customers"."name" ASC)"#)
        }

        @Test func `a non-text expression is cast to text`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Customer.columns.id.joined().queryFragment)
            #expect(
                rendering
                    == ISO.`9075`.Rendering(
                        sql: #"string_agg(CAST("customers"."id" AS TEXT), $1)"#,
                        values: [.text(",")]
                    )
            )
        }
    }
}

extension `Aggregate Tests` {
    @Suite struct `Aggregate statistics` {
        @Test func `each statistic renders its function`() throws {
            let amount = Fixtures.Purchase.columns.amount
            #expect(try PostgreSQL().render(amount.stddev().queryFragment).sql == #"stddev("purchases"."amount")"#)
            #expect(try PostgreSQL().render(amount.stddev(.population).queryFragment).sql == #"stddev_pop("purchases"."amount")"#)
            #expect(try PostgreSQL().render(amount.stddev(.sample).queryFragment).sql == #"stddev_samp("purchases"."amount")"#)
            #expect(try PostgreSQL().render(amount.variance().queryFragment).sql == #"variance("purchases"."amount")"#)
            #expect(try PostgreSQL().render(amount.variance(.population).queryFragment).sql == #"var_pop("purchases"."amount")"#)
            #expect(try PostgreSQL().render(amount.variance(.sample).queryFragment).sql == #"var_samp("purchases"."amount")"#)
        }

        @Test func `an optional numeric column aggregates`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Purchase.columns.discount.stddev().queryFragment)
            #expect(rendering.sql == #"stddev("purchases"."discount")"#)
        }

        @Test func `a filter renders after the call`() throws {
            let columns = Fixtures.Purchase.columns
            let rendering = try PostgreSQL().render(columns.amount.variance(filter: columns.isPaid).queryFragment)
            #expect(rendering.sql == #"variance("purchases"."amount") FILTER (WHERE "purchases"."isPaid")"#)
        }

        @Test func `a table selects the statistic`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Purchase.stddev { $0.amount }.query)
            #expect(rendering.sql == "SELECT stddev(\"purchases\".\"amount\")\nFROM \"purchases\"")
        }

        @Test func `a table selects the filtered statistic`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Purchase.variance(of: { $0.amount }, filter: { $0.isPaid }).query
            )
            #expect(rendering.sql.hasPrefix(#"SELECT variance("purchases"."amount") FILTER (WHERE "purchases"."isPaid")"#))
        }

        @Test func `a where clause selects the statistic`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Purchase.where { $0.isPaid }.stddev(of: { $0.amount }, filter: { $0.isPaid }).query
            )
            #expect(rendering.sql.hasPrefix(#"SELECT stddev("purchases"."amount") FILTER (WHERE "purchases"."isPaid")"#))
            #expect(rendering.sql.contains("WHERE"))
        }
    }
}

extension `Aggregate Tests` {
    @Suite struct `Aggregate ordered sets` {
        let purchase = Fixtures.Purchase.columns

        @Test func `a continuous percentile binds its fraction and orders within the group`() throws {
            let rendering = try PostgreSQL().render(purchase.amount.percentile(continuous: 0.5).queryFragment)
            #expect(
                rendering
                    == ISO.`9075`.Rendering(
                        sql: #"percentile_cont($1) WITHIN GROUP (ORDER BY "purchases"."amount")"#,
                        values: [.double(0.5)]
                    )
            )
        }

        @Test func `a discrete percentile keeps the value type`() throws {
            let rendering = try PostgreSQL().render(purchase.customerID.percentile(discrete: 0.9, filter: purchase.isPaid).queryFragment)
            #expect(rendering.sql == #"percentile_disc($1) WITHIN GROUP (ORDER BY "purchases"."customerID") FILTER (WHERE "purchases"."isPaid")"#)
        }

        @Test func `mode takes no arguments`() throws {
            let rendering = try PostgreSQL().render(purchase.customerID.mode().queryFragment)
            #expect(rendering.sql == #"mode() WITHIN GROUP (ORDER BY "purchases"."customerID")"#)
        }
    }
}

extension `Aggregate Tests` {
    @Suite struct `Aggregate booleans and correlations` {
        let purchase = Fixtures.Purchase.columns

        @Test func `boolean aggregates render their names`() throws {
            #expect(try PostgreSQL().render(purchase.isPaid.conjunction().queryFragment).sql == #"bool_and("purchases"."isPaid")"#)
            #expect(try PostgreSQL().render(purchase.isPaid.disjunction().queryFragment).sql == #"bool_or("purchases"."isPaid")"#)
        }

        @Test func `two-variable statistics take both expressions`() throws {
            #expect(
                try PostgreSQL().render(purchase.amount.corr(purchase.discount).queryFragment).sql
                    == #"corr("purchases"."amount", "purchases"."discount")"#
            )
            #expect(
                try PostgreSQL().render(purchase.amount.covariance(purchase.customerID, .sample).queryFragment).sql
                    == #"covar_samp("purchases"."amount", "purchases"."customerID")"#
            )
            #expect(
                try PostgreSQL().render(purchase.amount.regression(.slope, against: purchase.discount).queryFragment).sql
                    == #"regr_slope("purchases"."amount", "purchases"."discount")"#
            )
        }
    }
}
