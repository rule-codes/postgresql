import ISO_9075_Foundation
import PostgreSQL
import SQL
import SQL_Macros
import Testing
import Time

extension `Formatting Tests` {
    @Suite struct `Formatting functions` {
        let columns = Fixtures.Invoice.columns

        @Test func `to_char binds the format for timestamps and numbers`() throws {
            #expect(
                try PostgreSQL().render(columns.issuedAt.formatted("YYYY-MM-DD").queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"to_char("invoices"."issuedAt", $1)"#,
                        values: [.text("YYYY-MM-DD")]
                    )
            )
            #expect(try PostgreSQL().render(columns.amount.formatted("999D99").queryFragment).sql == #"to_char("invoices"."amount", $1)"#)
            #expect(try PostgreSQL().render(columns.id.formatted("0000").queryFragment).sql == #"to_char("invoices"."id", $1)"#)
        }

        @Test func `parsing functions bind the format`() throws {
            let date: some SQL.Query.Expression<Time.Instant> = columns.reference.date(format: "YYYY-MM-DD")
            #expect(
                try PostgreSQL().render(date.queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"to_date("invoices"."reference", $1)"#,
                        values: [.text("YYYY-MM-DD")]
                    )
            )
            #expect(try PostgreSQL().render(columns.reference.instant(format: "YYYY").queryFragment).sql == #"to_timestamp("invoices"."reference", $1)"#)
            #expect(try PostgreSQL().render(columns.reference.number(format: "999").queryFragment).sql == #"to_number("invoices"."reference", $1)"#)
        }

        @Test func `to_timestamp converts epoch seconds`() throws {
            let timestamp: some SQL.Query.Expression<Time.Instant> = columns.amount.instant()
            #expect(try PostgreSQL().render(timestamp.queryFragment).sql == #"to_timestamp("invoices"."amount")"#)
        }

        @Test func `age with and without a reference`() throws {
            #expect(try PostgreSQL().render(columns.issuedAt.age().queryFragment).sql == #"age("invoices"."issuedAt")"#)
            #expect(try PostgreSQL().render(columns.issuedAt.age(from: PostgreSQL.Timestamp.now()).queryFragment).sql == #"age("invoices"."issuedAt", now())"#)
        }

        @Test func `justify functions`() throws {
            #expect(try PostgreSQL().render(columns.reference.justified(.days).queryFragment).sql == #"justify_days("invoices"."reference")"#)
            #expect(try PostgreSQL().render(columns.reference.justified(.hours).queryFragment).sql == #"justify_hours("invoices"."reference")"#)
            #expect(try PostgreSQL().render(columns.reference.justified(.interval).queryFragment).sql == #"justify_interval("invoices"."reference")"#)
        }
    }
}
