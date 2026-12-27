import Cardinal
import Difference
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

extension `Search Tests` {
    @Suite struct `Text search vectors and queries` {
        let document = Fixtures.Document.columns

        @Test func `a vector inlines its configuration`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Search.vector(document.title, configuration: .english).fragment)
            #expect(rendering == ISO.`9075`.`2`.Rendering(sql: #"to_tsvector('english'::regconfig, "documents"."title")"#, values: []))
        }

        @Test func `a query binds its text and defaults to web syntax`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Search.query("swift sql", configuration: .english).fragment)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: "websearch_to_tsquery('english'::regconfig, $1)",
                        values: [.text("swift sql")]
                    )
            )
        }

        @Test func `each syntax names its parser`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.Search.query("a & b", syntax: .standard, configuration: .simple).fragment).sql
                    == "to_tsquery('simple'::regconfig, $1)"
            )
            #expect(
                try PostgreSQL().render(PostgreSQL.Search.query("a b", syntax: .phrase, configuration: .simple).fragment).sql
                    == "phraseto_tsquery('simple'::regconfig, $1)"
            )
        }

        @Test func `a configuration name is escaped as a literal`() throws {
            let rendering = try PostgreSQL().render(
                PostgreSQL.Search.vector(document.title, configuration: PostgreSQL.Search.Configuration("o'hare")).fragment
            )
            #expect(rendering.sql == #"to_tsvector('o''hare'::regconfig, "documents"."title")"#)
        }

        @Test func `bound vectors and queries are cast`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.Search.Vector("a:1").fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: "CAST($1 AS TSVECTOR)",
                        values: [.text("a:1")]
                    )
            )
            #expect(try PostgreSQL().render(PostgreSQL.Search.Query("a & b").fragment).sql == "CAST($1 AS TSQUERY)")
        }
    }
}

extension `Search Tests` {
    @Suite struct `Text search matching and ranking` {
        let document = Fixtures.Document.columns

        @Test func `a vector column matches a query`() throws {
            let rendering = try PostgreSQL().render(
                document.search.matches(PostgreSQL.Search.query("swift", configuration: .english)).fragment
            )
            #expect(rendering.sql == #"("documents"."search" @@ websearch_to_tsquery('english'::regconfig, $1))"#)
        }

        @Test func `a text column matches through a vector`() throws {
            let rendering = try PostgreSQL().render(
                document.body.matches(PostgreSQL.Search.query("swift", configuration: .english), configuration: .english).fragment
            )
            #expect(rendering.sql == #"(to_tsvector('english'::regconfig, "documents"."body") @@ websearch_to_tsquery('english'::regconfig, $1))"#)
        }

        @Test func `ranks inline their normalization`() throws {
            let query = PostgreSQL.Search.query("swift", configuration: .english)
            #expect(
                try PostgreSQL().render(document.search.rank(query).fragment).sql
                    == #"ts_rank("documents"."search", websearch_to_tsquery('english'::regconfig, $1), 0)"#
            )
            #expect(
                try PostgreSQL().render(document.search.rank(covering: query, normalization: [.logarithmic.length, .unitRange]).fragment).sql
                    == #"ts_rank_cd("documents"."search", websearch_to_tsquery('english'::regconfig, $1), 33)"#
            )
        }

        @Test func `vector edits inline the weight`() throws {
            #expect(try PostgreSQL().render(document.search.weighted(.a).fragment).sql == #"setweight("documents"."search", 'A')"#)
            #expect(try PostgreSQL().render(document.search.stripped().fragment).sql == #"strip("documents"."search")"#)
            #expect(try PostgreSQL().render(document.search.lexemes().fragment).sql == #"length("documents"."search")"#)
        }

        @Test func `queries combine`() throws {
            let swift = PostgreSQL.Search.query("swift", syntax: .plain, configuration: .simple)
            let sql = PostgreSQL.Search.query("sql", syntax: .plain, configuration: .simple)
            #expect(
                try PostgreSQL().render(swift.and(sql).fragment).sql
                    == "(plainto_tsquery('simple'::regconfig, $1) && plainto_tsquery('simple'::regconfig, $2))"
            )
            #expect(try PostgreSQL().render(swift.negated().fragment).sql == "(!! plainto_tsquery('simple'::regconfig, $1))")
            #expect(
                try PostgreSQL().render(swift.followed(by: sql, distance: 2).fragment).sql
                    == "tsquery_phrase(plainto_tsquery('simple'::regconfig, $1), plainto_tsquery('simple'::regconfig, $2), 2)"
            )
        }

        @Test func `a headline binds its options`() throws {
            let rendering = try PostgreSQL().render(
                document.title.headline(
                    PostgreSQL.Search.query("swift", configuration: .english),
                    options: PostgreSQL.Search.Headline(selection: .init(start: "<b>", stop: "</b>"), words: .init(maximum: 20)),
                    configuration: .english
                )
                .fragment
            )
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"ts_headline('english'::regconfig, "documents"."title", websearch_to_tsquery('english'::regconfig, $1), $2)"#,
                        values: [.text("swift"), .text(#"StartSel="<b>", StopSel="</b>", MaxWords=20"#)]
                    )
            )
        }

        @Test func `a headline writes every option it has, and doubles each quote in a text`() throws {
            let options = PostgreSQL.Search.Headline(
                selection: .init(start: #"<b class="a">"#, stop: "\"\u{301}"),
                words: .init(minimum: 2, maximum: 9, short: 1),
                highlightAll: false,
                fragments: .init(maximum: 3, delimiter: " … ")
            )
            let rendering = try PostgreSQL().render(
                document.title.headline(PostgreSQL.Search.query("swift", configuration: .english), options: options, configuration: .english).fragment
            )
            #expect(
                rendering.values.last
                    == .text(
                        #"StartSel="<b class=""a"">", StopSel=""""# + "\u{301}"
                            + #"", MaxWords=9, MinWords=2, ShortWord=1, HighlightAll=false, MaxFragments=3, FragmentDelimiter=" … ""#
                    )
            )
        }

        @Test func `a headline without options passes none`() throws {
            let rendering = try PostgreSQL().render(
                document.title.headline(PostgreSQL.Search.query("swift", configuration: .english), configuration: .english).fragment
            )
            #expect(rendering.values == [.text("swift")])
        }
    }
}

extension `Search Tests` {
    @Suite struct `Text search definitions` {
        @Test func `a generated search vector weighs its sources`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Document.vector(
                    "search",
                    sources: [.init(\.title, weight: .a), .init(\.body, weight: .b)],
                    configuration: .english
                )
                .query
            )
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql:
                            #"ALTER TABLE "documents" ADD COLUMN "search" TSVECTOR GENERATED ALWAYS AS (setweight(to_tsvector('english'::regconfig, coalesce("title", '')), 'A') || setweight(to_tsvector('english'::regconfig, coalesce("body", '')), 'B')) STORED"#,
                        values: []
                    )
            )
        }

        @Test func `a search vector is added only where it is absent on request`() throws {
            let statement = Fixtures.Document.vector("search", sources: [.init(\.title, weight: .d)], existing: .ignored, configuration: .simple)
            #expect(
                try PostgreSQL().render(statement.query).sql
                    == #"ALTER TABLE "documents" ADD COLUMN IF NOT EXISTS "search" TSVECTOR GENERATED ALWAYS AS (setweight(to_tsvector('simple'::regconfig, coalesce("title", '')), 'D')) STORED"#
            )
        }

        @Test func `a search index names its method`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.Document.index(on: \.search).query).sql
                    == #"CREATE INDEX "idx_documents_search_gin" ON "documents" USING GIN ("search")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.Document.index(.gist, name: "documents_search", on: \.search).query).sql
                    == #"CREATE INDEX "documents_search" ON "documents" USING GIST ("search")"#
            )
        }
    }
}
