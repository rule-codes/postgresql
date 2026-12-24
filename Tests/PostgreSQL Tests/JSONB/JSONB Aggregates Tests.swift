import Byte
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

extension `JSONB Tests` {
    @Suite struct `JSONB aggregates` {
        @Test func `json and jsonb aggregates`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.name.json().fragment).sql
                    == #"json_agg("users"."name")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.name.jsonb().fragment).sql
                    == #"jsonb_agg("users"."name")"#
            )
        }

        @Test func `jsonb aggregate with distinct and filter`() throws {
            #expect(
                try PostgreSQL().render(
                    Fixtures.Order.columns.id.jsonb(quantifier: .distinct, filter: Fixtures.Order.columns.isPaid)
                        .fragment
                ).sql == #"jsonb_agg(DISTINCT "orders"."id") FILTER (WHERE "orders"."isPaid")"#
            )
        }

        @Test func `jsonb aggregate with order`() throws {
            let sql = try PostgreSQL().render(
                Fixtures.User.columns.name.jsonb(order: Fixtures.User.columns.name.desc()).fragment
            ).sql
            #expect(sql.hasPrefix(#"jsonb_agg("users"."name" ORDER BY "#))
            #expect(sql.hasSuffix(")"))
        }

        @Test func `jsonb aggregate of a calculated expression`() throws {
            #expect(
                try PostgreSQL().render((Fixtures.Order.columns.amount * 2.0).jsonb().fragment)
                    == ISO.`9075`.`2`.Rendering(sql: #"jsonb_agg(("orders"."amount") * ($1))"#, values: [.double(2.0)])
            )
        }

        @Test func `table jsonb aggregate`() throws {
            let _: SQL.Select<PostgreSQL.JSON.Text?, Fixtures.Order, ()> = Fixtures.Order.jsonb { $0.id }
            let sql = try PostgreSQL().render(Fixtures.Order.jsonb { $0.id }.query).sql
            #expect(sql.contains(#"jsonb_agg("orders"."id")"#))
            #expect(sql.contains(#"FROM "orders""#))
        }

        @Test func `table jsonb aggregate with filter`() throws {
            let sql = try PostgreSQL().render(
                Fixtures.Order.jsonb(of: { $0.id }, filter: { $0.isPaid }).query
            ).sql
            #expect(sql.contains(#"jsonb_agg("orders"."id") FILTER (WHERE "orders"."isPaid")"#))
        }

        @Test func `where jsonb aggregate`() throws {
            let _: SQL.Select<PostgreSQL.JSON.Text?, Fixtures.Order, ()> = Fixtures.Order.where { $0.isPaid }.jsonb { $0.id }
            let sql = try PostgreSQL().render(Fixtures.Order.where { $0.isPaid }.jsonb { $0.id }.query).sql
            #expect(sql.contains(#"jsonb_agg("orders"."id")"#))
            #expect(sql.contains("WHERE"))
            #expect(sql.contains(#""orders"."isPaid""#))
        }

        @Test func `where jsonb aggregate with filter`() throws {
            let sql = try PostgreSQL().render(
                Fixtures.Order.where { $0.amount.gt(100.0) }.jsonb(of: { $0.id }, filter: { $0.isPaid }).query
            ).sql
            #expect(sql.contains(#"jsonb_agg("orders"."id") FILTER (WHERE "orders"."isPaid")"#))
            #expect(sql.contains("WHERE"))
        }
    }
}
