import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Trigger Tests` {}

extension `Trigger Tests` {
    @Suite struct `Trigger functions` {
        @Test func `a function is created as a PL-pgSQL trigger function`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Function(try PostgreSQL.Identifier("touch")).create(body: "BEGIN RETURN NEW; END;").query)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: "CREATE OR REPLACE FUNCTION \"touch\"() RETURNS trigger LANGUAGE plpgsql AS $function$\nBEGIN RETURN NEW; END;\n$function$",
                        values: []
                    )
            )
        }

        @Test func `a body containing the usual tag is quoted under one it doesn't contain`() throws {
            let body = "BEGIN RAISE NOTICE '$function$ and $function_1$'; RETURN NEW; END;"
            let rendering = try PostgreSQL().render(PostgreSQL.Function(try PostgreSQL.Identifier("touch")).create(body: body).query)
            #expect(
                rendering.sql
                    == "CREATE OR REPLACE FUNCTION \"touch\"() RETURNS trigger LANGUAGE plpgsql AS $function_2$\n\(body)\n$function_2$"
            )
        }

        @Test func `a schema qualifies the function`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Function(try PostgreSQL.Identifier("touch"), schema: "audit").drop(missing: .ignored, .cascade).query)
            #expect(rendering.sql == #"DROP FUNCTION IF EXISTS "audit"."touch"() CASCADE"#)
        }
    }
}

extension `Trigger Tests` {
    @Suite struct `Triggers` {
        let touch: PostgreSQL.Function

        init() throws {
            touch = PostgreSQL.Function(try PostgreSQL.Identifier("touch"))
        }

        @Test func `a trigger names its timing, events and function`() throws {
            let trigger = PostgreSQL.Trigger<Fixtures.Order>(try PostgreSQL.Identifier("orders_touch"), .before, [.insert, .update], executing: touch)
            #expect(
                try PostgreSQL().render(trigger.create().query).sql
                    == #"CREATE TRIGGER "orders_touch" BEFORE INSERT OR UPDATE ON "orders" FOR EACH ROW EXECUTE FUNCTION "touch"()"#
            )
        }

        @Test func `an update event names its columns`() throws {
            let trigger = PostgreSQL.Trigger<Fixtures.Order>(
                try PostgreSQL.Identifier("orders_status"),
                .after,
                [.update(of: \.status, \.total), .delete],
                level: .statement,
                executing: touch
            )
            #expect(
                try PostgreSQL().render(trigger.create(.replace).query).sql
                    == #"CREATE OR REPLACE TRIGGER "orders_status" AFTER UPDATE OF "status", "total" OR DELETE ON "orders" FOR EACH STATEMENT EXECUTE FUNCTION "touch"()"#
            )
        }

        @Test func `a condition renders as WHEN before the function`() throws {
            let trigger = PostgreSQL.Trigger<Fixtures.Order>(
                try PostgreSQL.Identifier("orders_paid"),
                .after,
                [.update],
                when: "OLD.\"status\" IS DISTINCT FROM NEW.\"status\"",
                executing: touch
            )
            #expect(
                try PostgreSQL().render(trigger.create().query).sql
                    == #"CREATE TRIGGER "orders_paid" AFTER UPDATE ON "orders" FOR EACH ROW WHEN (OLD."status" IS DISTINCT FROM NEW."status") EXECUTE FUNCTION "touch"()"#
            )
        }

        @Test func `an update event of one column names that column`() throws {
            let trigger = PostgreSQL.Trigger<Fixtures.Order>(try PostgreSQL.Identifier("orders_total"), .after, [.update(of: \.total)], executing: touch)
            #expect(try PostgreSQL().render(trigger.create().query).sql.contains(#" AFTER UPDATE OF "total" ON "orders" "#))
        }

        @Test func `a trigger drops from its table`() throws {
            let trigger = PostgreSQL.Trigger<Fixtures.Order>(try PostgreSQL.Identifier("orders_touch"), .after, [.truncate], level: .statement, executing: touch)
            #expect(try PostgreSQL().render(trigger.drop(missing: .ignored).query).sql == #"DROP TRIGGER IF EXISTS "orders_touch" ON "orders""#)
        }
    }
}
