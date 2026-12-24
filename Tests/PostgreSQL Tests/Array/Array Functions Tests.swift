import Cardinal
import Difference
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

extension `Array Tests` {
    @Suite struct `Array operators` {
        let article = Fixtures.Article.columns

        @Test func `containment binds the other array`() throws {
            let rendering = try PostgreSQL().render(article.tags.contains(PostgreSQL.Array<String>(["swift"])).fragment)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"("articles"."tags" @> $1)"#,
                        values: [.array([.text("swift")], of: .text)]
                    )
            )
        }

        @Test func `containment and overlap compare two columns`() throws {
            #expect(
                try PostgreSQL().render(article.tags.isContained(by: article.aliases).fragment).sql
                    == #"("articles"."tags" <@ "articles"."aliases")"#
            )
            #expect(
                try PostgreSQL().render(article.aliases.overlaps(article.tags).fragment).sql
                    == #"("articles"."aliases" && "articles"."tags")"#
            )
        }

        @Test func `concatenation keeps the array type`() throws {
            #expect(
                try PostgreSQL().render(article.tags.concatenated(with: article.aliases).fragment).sql
                    == #"("articles"."tags" || "articles"."aliases")"#
            )
        }
    }
}

extension `Array Tests` {
    @Suite struct `Array functions` {
        let article = Fixtures.Article.columns

        @Test func `element edits bind the element`() throws {
            #expect(
                try PostgreSQL().render(article.tags.appending("new").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"array_append("articles"."tags", $1)"#,
                        values: [.text("new")]
                    )
            )
            #expect(
                try PostgreSQL().render(article.tags.prepending("first").fragment).sql
                    == #"array_prepend($1, "articles"."tags")"#
            )
            #expect(
                try PostgreSQL().render(article.tags.removing("old").fragment).sql
                    == #"array_remove("articles"."tags", $1)"#
            )
            #expect(
                try PostgreSQL().render(article.tags.replacing("old", with: "new").fragment).sql
                    == #"array_replace("articles"."tags", $1, $2)"#
            )
        }

        @Test func `positions inline their start`() throws {
            #expect(
                try PostgreSQL().render(article.tags.position(of: "swift").fragment).sql
                    == #"array_position("articles"."tags", $1)"#
            )
            #expect(
                try PostgreSQL().render(article.tags.position(of: "swift", from: 2).fragment).sql
                    == #"array_position("articles"."tags", $1, 2)"#
            )
            #expect(
                try PostgreSQL().render(article.tags.positions(of: "swift").fragment).sql
                    == #"array_positions("articles"."tags", $1)"#
            )
        }

        @Test func `subscripts and slices are one-based`() throws {
            #expect(try PostgreSQL().render(article.tags.element(at: 1).fragment).sql == #"("articles"."tags")[1]"#)
            #expect(try PostgreSQL().render(article.tags.slice(2...3).fragment).sql == #"("articles"."tags")[2:3]"#)
        }

        @Test func `sizes inline their dimension`() throws {
            #expect(try PostgreSQL().render(article.tags.cardinality().fragment).sql == #"cardinality("articles"."tags")"#)
            #expect(try PostgreSQL().render(article.tags.length().fragment).sql == #"array_length("articles"."tags", 1)"#)
            #expect(try PostgreSQL().render(article.aliases.upper().fragment).sql == #"array_upper("articles"."aliases", 1)"#)
            #expect(try PostgreSQL().render(article.tags.rank().fragment).sql == #"array_ndims("articles"."tags")"#)
        }

        @Test func `text conversion binds its separator and null text`() throws {
            #expect(
                try PostgreSQL().render(article.tags.joined(separator: ", ").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"array_to_string("articles"."tags", $1)"#,
                        values: [.text(", ")]
                    )
            )
            #expect(
                try PostgreSQL().render(article.title.split(separator: " ", null: "-").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"string_to_array("articles"."title", $1, $2)"#,
                        values: [.text(" "), .text("-")]
                    )
            )
        }

        @Test func `a filled array inlines its length`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.Array<Int>.fill(0, count: 3).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: "array_fill($1, ARRAY[3])",
                        values: [.int(0)]
                    )
            )
        }

        @Test func `unnest expands an array into rows`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Series.unnest(article.tags).fragment).sql == #"unnest("articles"."tags")"#)
        }

        @Test func `membership uses a quantified comparison`() throws {
            let rendering = try PostgreSQL().render(article.title.eq(.any(article.tags)).fragment)
            #expect(rendering.sql == #"("articles"."title") = ANY ("articles"."tags")"#)
        }
    }
}
