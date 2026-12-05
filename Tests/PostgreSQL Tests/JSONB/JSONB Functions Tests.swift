import Byte
import Cardinal
import Difference
import ISO_9075_Foundation
import PostgreSQL
import SQL
import SQL_Macros
import Testing

extension `JSONB Tests` {
    @Suite struct `JSONB functions` {
        @Test func `set binds path and document`() throws {
            let fragment = Fixtures.User.columns.settings.setting(["theme"], to: "dark").queryFragment
            #expect(try PostgreSQL().render(fragment).sql == #"jsonb_set("users"."settings", $1::text[], $2::jsonb, $3)"#)
            #expect(fragment.debugDescription == #"jsonb_set("users"."settings", ARRAY['theme']::text[], '"dark"'::jsonb, TRUE)"#)
        }

        @Test func `set binds path elements rather than spelling them`() {
            let fragment = Fixtures.User.columns.settings.setting(Fixtures.reservedPath, to: "dark", ifMissing: .skip)
                .queryFragment
            #expect(
                fragment.debugDescription
                    == #"jsonb_set("users"."settings", ARRAY['a,b', 'o''brien', '}']::text[], '"dark"'::jsonb, FALSE)"#
            )
        }

        @Test func `insert binds path, document and position`() throws {
            let fragment = Fixtures.User.columns.settings.inserting("dark", at: Fixtures.reservedPath, placement: .after)
                .queryFragment
            #expect(try PostgreSQL().render(fragment).sql == #"jsonb_insert("users"."settings", $1::text[], $2::jsonb, $3)"#)
            #expect(
                fragment.debugDescription
                    == #"jsonb_insert("users"."settings", ARRAY['a,b', 'o''brien', '}']::text[], '"dark"'::jsonb, TRUE)"#
            )
        }

        @Test func `processing functions`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.compacted().queryFragment).sql
                    == #"jsonb_strip_nulls("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.pretty().queryFragment).sql
                    == #"jsonb_pretty("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.metadata.type().queryFragment).sql
                    == #"jsonb_typeof("users"."metadata")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.arrayLength().gt(5).queryFragment)
                    == ISO.`9075`.Rendering(sql: #"(jsonb_array_length("users"."settings")) > ($1)"#, values: [.int(5)])
            )
        }

        @Test func `path extraction functions bind a variadic text array`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.extract(["a", "b"]).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"jsonb_extract_path("users"."settings", VARIADIC $1::text[])"#,
                        values: [.array([.text("a"), .text("b")], of: .text)]
                    )
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.extract(["a"], format: .json, as: String.self).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"json_extract_path_text("users"."settings", VARIADIC $1::text[])"#,
                        values: [.array([.text("a")], of: .text)]
                    )
            )
        }

        @Test func `jsonpath functions cast the bound path`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.contains(path: "$.theme").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"jsonb_path_exists("users"."settings", $1::jsonpath)"#, values: [.text("$.theme")])
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.query(path: "$.items[*]").queryFragment)
                    == ISO.`9075`.Rendering(sql: #"jsonb_path_query("users"."settings", $1::jsonpath)"#, values: [.text("$.items[*]")])
            )
        }

        @Test func `set-returning functions`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.elements().queryFragment).sql
                    == #"jsonb_array_elements("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.elements(format: .json).queryFragment).sql
                    == #"json_array_elements("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.elements(as: String.self).queryFragment).sql
                    == #"jsonb_array_elements_text("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.elements(format: .json, as: String.self).queryFragment).sql
                    == #"json_array_elements_text("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.each().queryFragment).sql
                    == #"jsonb_each("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.each(as: String.self).queryFragment).sql
                    == #"jsonb_each_text("users"."settings")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.settings.keys().queryFragment).sql
                    == #"jsonb_object_keys("users"."settings")"#
            )
        }

        @Test func `conversion functions`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.id.encoded(as: .jsonb).queryFragment).sql
                    == #"to_jsonb("users"."id")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.name.encoded(as: .json).queryFragment).sql
                    == #"to_json("users"."name")"#
            )
            #expect(
                try PostgreSQL().render(Fixtures.User.columns.tags.encoded().queryFragment).sql
                    == #"array_to_json("users"."tags")"#
            )
        }

        @Test func `build array renders its arguments in order`() throws {
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.buildArray(Fixtures.User.columns.name, Fixtures.User.columns.id).queryFragment
                ).sql == #"jsonb_build_array("users"."name", "users"."id")"#
            )
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.buildArray(Fixtures.User.columns.name, format: .json).queryFragment
                ).sql == #"json_build_array("users"."name")"#
            )
            #expect(try PostgreSQL().render(PostgreSQL.JSON.buildArray().queryFragment).sql == "jsonb_build_array()")
        }

        @Test func `build arrays nest`() throws {
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.buildArray(
                        Fixtures.User.columns.name,
                        PostgreSQL.JSON.buildArray(Fixtures.User.columns.id, Fixtures.User.columns.name.encoded(as: .jsonb))
                    ).queryFragment
                ).sql == #"jsonb_build_array("users"."name", jsonb_build_array("users"."id", to_jsonb("users"."name")))"#
            )
        }

        @Test func `build object binds its keys`() throws {
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.object(("name", Fixtures.User.columns.name), ("id", Fixtures.User.columns.id))
                        .queryFragment
                )
                    == ISO.`9075`.Rendering(
                        sql: #"jsonb_build_object($1, "users"."name", $2, "users"."id")"#,
                        values: [.text("name"), .text("id")]
                    )
            )
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.object(("name", Fixtures.User.columns.name), format: .json).queryFragment
                ).sql == #"json_build_object($1, "users"."name")"#
            )
        }

        @Test func `object binds keys and values as text arrays`() throws {
            #expect(
                try PostgreSQL().render(
                    PostgreSQL.JSON.object(keys: ["name", "email"], values: ["Alice", "alice@example.com"], format: .json)
                        .queryFragment
                )
                    == ISO.`9075`.Rendering(
                        sql: "json_object($1::text[], $2::text[])",
                        values: [
                            .array([.text("name"), .text("email")], of: .text),
                            .array([.text("Alice"), .text("alice@example.com")], of: .text),
                        ]
                    )
            )
            #expect(
                PostgreSQL.JSON.object(keys: ["a,b", "}"], values: ["o'brien", "{x}"]).queryFragment.debugDescription
                    == "jsonb_object(ARRAY['a,b', '}']::text[], ARRAY['o''brien', '{x}']::text[])"
            )
        }

        @Test func `row renders the table row`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.JSON.row(Fixtures.User.self).queryFragment).sql
                    == #"row_to_json("users".*)"#
            )
        }
    }
}
