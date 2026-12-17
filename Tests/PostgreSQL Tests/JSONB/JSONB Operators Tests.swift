import Byte
import Cardinal
import Difference
import ISO_9075
import PostgreSQL
import SQL
import SQL_Macros
import Testing

extension `JSONB Tests` {
    @Suite struct `JSONB operators` {
        @Test func `field binds the key`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.field("theme").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" -> $1)"#, values: [.text("theme")])
            )
        }

        @Test func `field as text binds the key`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.field("theme", as: String.self).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" ->> $1)"#, values: [.text("theme")])
            )
        }

        @Test func `fields chain`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.field("preferences").field("ui").field("theme", as: String.self).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"((("users"."settings" -> $1) -> $2) ->> $3)"#,
                        values: [.text("preferences"), .text("ui"), .text("theme")]
                    )
            )
        }

        @Test func `element inlines an integer index`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.element(at: 0).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" -> 0)"#, values: [])
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.element(at: 1, as: String.self).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" ->> 1)"#, values: [])
            )
        }

        @Test func `path extraction binds a text array`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.value(at: ["address", "city"]).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"("users"."settings" #> $1::text[])"#,
                        values: [.array([.text("address"), .text("city")], of: .text)]
                    )
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.value(at: ["contact", "email"], as: String.self).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"("users"."settings" #>> $1::text[])"#,
                        values: [.array([.text("contact"), .text("email")], of: .text)]
                    )
            )
        }

        @Test func `path extraction binds elements rather than spelling them`() {
            #expect(
                Fixtures.User.columns.settings.value(at: Fixtures.reservedPath).queryFragment.debugDescription
                    == #"("users"."settings" #> ARRAY['a,b', 'o''brien', '}']::text[])"#
            )
            #expect(
                Fixtures.User.columns.settings.value(at: Fixtures.reservedPath, as: String.self).queryFragment.debugDescription
                    == #"("users"."settings" #>> ARRAY['a,b', 'o''brien', '}']::text[])"#
            )
        }

        @Test func `an empty path stays a typed empty array`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.value(at: []).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" #> $1::text[])"#, values: [.array([], of: .text)])
            )
        }

        @Test func `containment binds a jsonb document`() throws {
            let contains = Fixtures.User.columns.settings.contains(["theme": "dark"]).queryFragment
            #expect(try PostgreSQL().render(contains).sql == #"("users"."settings" @> $1::jsonb)"#)
            #expect(contains.debugDescription == #"("users"."settings" @> '{"theme":"dark"}'::jsonb)"#)

            let containedBy = Fixtures.User.columns.settings.isContained(by: ["theme": "dark", "language": "en"]).queryFragment
            #expect(try PostgreSQL().render(containedBy).sql == #"("users"."settings" <@ $1::jsonb)"#)
            #expect(containedBy.debugDescription == #"("users"."settings" <@ '{"language":"en","theme":"dark"}'::jsonb)"#)
        }

        @Test func `containment document binds as json`() throws {
            let values = try PostgreSQL().render(Fixtures.User.columns.settings.contains(["notifications": true]).queryFragment).values
            #expect(values.count == 1)
            #expect(values.first.map { if case .json = $0 { true } else { false } } == true)
        }

        @Test func `key existence binds the key`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.hasKey("notifications").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" ? $1)"#, values: [.text("notifications")])
            )
        }

        @Test func `any and all key existence bind a text array`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.hasAny(of: ["theme", "appearance"]).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"("users"."settings" ?| $1::text[])"#,
                        values: [.array([.text("theme"), .text("appearance")], of: .text)]
                    )
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.hasAll(of: ["theme", "language"]).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"("users"."settings" ?& $1::text[])"#,
                        values: [.array([.text("theme"), .text("language")], of: .text)]
                    )
            )
        }

        @Test func `concatenation binds a jsonb document`() throws {
            let concat = Fixtures.User.columns.settings.concat(["theme": "light"]).queryFragment
            #expect(try PostgreSQL().render(concat).sql == #"("users"."settings" || $1::jsonb)"#)
            #expect(concat.debugDescription == #"("users"."settings" || '{"theme":"light"}'::jsonb)"#)
        }

        @Test func `deletion by key, keys, index and path`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.removing("theme").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" - $1)"#, values: [.text("theme")])
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.removing(keys: ["a", "b"]).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"("users"."settings" - $1::text[])"#,
                        values: [.array([.text("a"), .text("b")], of: .text)]
                    )
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.removing(at: 2).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" - 2)"#, values: [])
            )
            #expect(
                Fixtures.User.columns.settings.removing(path: Fixtures.reservedPath).queryFragment.debugDescription
                    == #"("users"."settings" #- ARRAY['a,b', 'o''brien', '}']::text[])"#
            )
        }

        @Test func `manipulation keeps the typed jsonb value`() throws {
            let _: PostgreSQL.JSONB<[String: String]>.Type = Fixtures.queryValue(of: Fixtures.User.columns.metadata.removing("k"))
            let _: PostgreSQL.JSONB<[String: String]>.Type = Fixtures.queryValue(of: Fixtures.User.columns.metadata.concat(["k": "v"]))
            let _: PostgreSQL.JSON.Text.Type = Fixtures.queryValue(of: Fixtures.User.columns.settings.removing(at: 0))
            let _: PostgreSQL.JSON.Text?.Type = Fixtures.queryValue(of: Fixtures.User.columns.preferences.removing("k"))
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.metadata.removing("k").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."metadata" - $1)"#, values: [.text("k")])
            )
        }

        @Test func `jsonpath operators cast the bound path`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.exists(path: "$.theme").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" @? $1::jsonpath)"#, values: [.text("$.theme")])
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.matches(path: #"$.age > 18"#).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"("users"."settings" @@ $1::jsonpath)"#, values: [.text("$.age > 18")])
            )
        }

        @Test func `operators combine with SQL predicates`() throws {
            let predicate = Fixtures.User.columns.settings.hasKey("theme") && Fixtures.User.columns.metadata.field("status", as: String.self).eq("active")
            #expect(
                try PostgreSQL().render(predicate.queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"(("users"."settings" ? $1)) AND ((("users"."metadata" ->> $2)) = ($3))"#,
                        values: [.text("theme"), .text("status"), .text("active")]
                    )
            )
        }
    }
}
