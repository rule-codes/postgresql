import ISO_9075
import PostgreSQL
import SQL
import SQL_Macros
import Testing

extension `With Tests` {
    @Suite struct `Common table expressions` {
        @Test func `a materialized expression renders its keyword`() throws {
            let rendering = try PostgreSQL().render(
                SQL.With {
                    `Window Aggregate Tests`.Fixtures.Score.where { $0.points > 10 }.select { Fixtures.Score.Columns(id: $0.id) }.materialized()
                } query: {
                    Fixtures.Score.all
                }
                .query
            )
            #expect(rendering.sql.hasPrefix(#"WITH "high_scores" AS MATERIALIZED ("#))
            #expect(rendering.values == [ISO.`9075`.Value.int(10)])
        }

        @Test func `a not materialized expression renders its keyword`() throws {
            let rendering = try PostgreSQL().render(
                SQL.With {
                    `Window Aggregate Tests`.Fixtures.Score.where { $0.points > 10 }.select { Fixtures.Score.Columns(id: $0.id) }.materialized(.notMaterialized)
                } query: {
                    Fixtures.Score.all
                }
                .query
            )
            #expect(rendering.sql.hasPrefix(#"WITH "high_scores" AS NOT MATERIALIZED ("#))
        }

        @Test func `a plain expression has no materialization keyword`() throws {
            let rendering = try PostgreSQL().render(
                SQL.With {
                    `Window Aggregate Tests`.Fixtures.Score.where { $0.points > 10 }.select { Fixtures.Score.Columns(id: $0.id) }
                } query: {
                    Fixtures.Score.all
                }
                .query
            )
            #expect(rendering.sql.hasPrefix(#"WITH "high_scores" AS ("#))
        }
    }
}

extension `With Tests` {
    enum Fixtures {
        @Table("high_scores")
        struct Score {
            let id: Int
        }
    }
}
