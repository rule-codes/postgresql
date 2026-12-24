import Cardinal
import Difference
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing
import Time

@Suite struct `Series Tests` {}

extension `Series Tests` {
    @Suite struct `Set-returning series` {
        @Test func `an integer series binds its bounds`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Series.generate(from: 1, through: 10).fragment)
            #expect(rendering == ISO.`9075`.`2`.Rendering(sql: "generate_series($1, $2)", values: [.int(1), .int(10)]))
        }

        @Test func `an integer series binds its step`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Series.generate(from: 0, through: 100, by: 10).fragment)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: "generate_series($1, $2, $3)",
                        values: [.int(0), .int(100), .int(10)]
                    )
            )
        }

        @Test func `a timestamp series inlines its interval`() throws {
            let event = Fixtures.Event.columns
            let rendering = try PostgreSQL().render(
                PostgreSQL.Series.generate(from: event.startsAt, through: event.endsAt, every: "1 day").fragment
            )
            #expect(rendering.sql == #"generate_series("events"."startsAt", "events"."endsAt", '1 day'::interval)"#)
        }

        @Test func `array subscripts render their dimension`() throws {
            let tags = Fixtures.Post.columns.tags
            #expect(
                try PostgreSQL().render(PostgreSQL.Series.subscripts(of: tags).fragment).sql
                    == #"generate_subscripts("posts"."tags", 1)"#
            )
            #expect(
                try PostgreSQL().render(PostgreSQL.Series.subscripts(of: tags, dimension: 1, .descending).fragment).sql
                    == #"generate_subscripts("posts"."tags", 1, TRUE)"#
            )
        }
    }
}

extension `Series Tests` {
    @Suite struct `Set-returning regular expressions` {
        let title = Fixtures.Post.columns.title

        @Test func `regexp_matches binds its pattern and flags`() throws {
            let rendering = try PostgreSQL().render(title.regexpMatches("a+").fragment)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"regexp_matches("posts"."title", $1, $2)"#,
                        values: [.text("a+"), .text("g")]
                    )
            )
        }

        @Test func `regexp_split_to_table binds flags only when given`() throws {
            #expect(
                try PostgreSQL().render(title.regexpSplitToTable(",").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"regexp_split_to_table("posts"."title", $1)"#,
                        values: [.text(",")]
                    )
            )
            #expect(
                try PostgreSQL().render(title.regexpSplitToTable(",", flags: "i").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"regexp_split_to_table("posts"."title", $1, $2)"#,
                        values: [.text(","), .text("i")]
                    )
            )
        }
    }
}
