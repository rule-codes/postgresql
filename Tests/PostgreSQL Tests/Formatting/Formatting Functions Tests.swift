import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing
import Time

extension `Formatting Tests` {
    @Suite struct `Formatting functions` {
        let columns = Fixtures.Invoice.columns

        @Test func `to_char binds the format for timestamps and numbers`() throws {
            #expect(
                try PostgreSQL().render(columns.issuedAt.formatted("YYYY-MM-DD").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"to_char("invoices"."issuedAt", $1)"#,
                        values: [.text("YYYY-MM-DD")]
                    )
            )
            #expect(try PostgreSQL().render(columns.amount.formatted("999D99").fragment).sql == #"to_char("invoices"."amount", $1)"#)
            #expect(try PostgreSQL().render(columns.id.formatted("0000").fragment).sql == #"to_char("invoices"."id", $1)"#)
        }

        @Test func `parsing functions bind the format`() throws {
            let date: some SQL.Query.Expression<Time.Instant> = columns.reference.date(format: "YYYY-MM-DD")
            #expect(
                try PostgreSQL().render(date.fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"to_date("invoices"."reference", $1)"#,
                        values: [.text("YYYY-MM-DD")]
                    )
            )
            #expect(try PostgreSQL().render(columns.reference.instant(format: "YYYY").fragment).sql == #"to_timestamp("invoices"."reference", $1)"#)
            #expect(try PostgreSQL().render(columns.reference.number(format: "999").fragment).sql == #"to_number("invoices"."reference", $1)"#)
        }

        @Test func `to_timestamp converts epoch seconds`() throws {
            let timestamp: some SQL.Query.Expression<Time.Instant> = columns.amount.instant()
            #expect(try PostgreSQL().render(timestamp.fragment).sql == #"to_timestamp("invoices"."amount")"#)
        }

        @Test func `age with and without a reference`() throws {
            #expect(try PostgreSQL().render(columns.issuedAt.age().fragment).sql == #"CAST(age("invoices"."issuedAt") AS TEXT)"#)
            #expect(try PostgreSQL().render(columns.issuedAt.age(from: PostgreSQL.Timestamp.now()).fragment).sql == #"CAST(age("invoices"."issuedAt", now()) AS TEXT)"#)
        }
    }
}
