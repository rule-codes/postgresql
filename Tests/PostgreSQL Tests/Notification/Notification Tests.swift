import Byte
import IETF_RFC_9562
import ISO_9075_2
import ISO_9075_3
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing
import Time

@Suite struct `Notification Tests` {}

extension `Notification Tests` {
    @Suite struct `Notification channels` {
        @Test func `notify binds the channel and the payload`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Notification.Channel(try PostgreSQL.Identifier("events")).notify("hello").query)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: "SELECT pg_notify($1, $2)",
                        values: [.text("events"), .text("hello")]
                    )
            )
        }

        @Test func `a JSON channel encodes its payload as text`() throws {
            let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<`Trigger Tests`.Fixtures.Order>>(json: try PostgreSQL.Identifier("orders"))
            let change = PostgreSQL.Notification.Change(
                operation: .insert,
                new: `Trigger Tests`.Fixtures.Order(id: 1, status: "open", total: 2),
                old: nil
            )
            let rendering = try PostgreSQL().render(channel.notify(change).query)
            #expect(rendering.values.last == .text(#"{"new":{"id":1,"status":"open","total":2.0},"operation":"INSERT"}"#))
        }

        @Test func `unlisten stops every channel`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Notification.unlisten().query).sql == "UNLISTEN *")
        }
    }
}

extension `Notification Tests` {
    @Suite struct `Notification triggers` {
        let channel: PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<`Trigger Tests`.Fixtures.Order>>

        init() throws {
            channel = PostgreSQL.Notification.Channel(json: try PostgreSQL.Identifier("order_changes"))
        }

        @Test func `setting up creates the function and replaces the trigger`() throws {
            let statements = try channel.install(on: `Trigger Tests`.Fixtures.Order.self).map { try PostgreSQL().render($0.query).sql }
            #expect(statements.count == 3)
            #expect(statements[0].hasPrefix(#"CREATE OR REPLACE FUNCTION "orders_order_changes_notify"() RETURNS trigger"#))
            #expect(statements[0].contains("payload text := json_build_object('operation', TG_OP, 'new', CASE WHEN TG_OP <> 'DELETE' THEN row_to_json(NEW) END)::text;"))
            #expect(statements[0].contains("PERFORM pg_notify('order_changes', payload);"))
            #expect(statements[1] == #"DROP TRIGGER IF EXISTS "orders_order_changes_trigger" ON "orders""#)
            #expect(
                statements[2]
                    == #"CREATE TRIGGER "orders_order_changes_trigger" AFTER INSERT OR UPDATE OR DELETE ON "orders" FOR EACH ROW EXECUTE FUNCTION "orders_order_changes_notify"()"#
            )
        }

        @Test func `old rows are included on request`() throws {
            let statements = try channel.install(on: `Trigger Tests`.Fixtures.Order.self, [.update], rows: .both).map { try PostgreSQL().render($0.query).sql }
            #expect(statements[0].contains("'old', CASE WHEN TG_OP <> 'INSERT' THEN row_to_json(OLD) END"))
            #expect(statements[2].contains("AFTER UPDATE ON"))
        }

        @Test func `generated names stay within 63 bytes and keep long channels apart`() throws {
            typealias Change = PostgreSQL.Notification.Change<`Trigger Tests`.Fixtures.Order>
            let long = String(repeating: "c", count: 56)
            let first = PostgreSQL.Notification.Channel<Change>(changes: try PostgreSQL.Identifier(long + "_one"))
            let second = PostgreSQL.Notification.Channel<Change>(changes: try PostgreSQL.Identifier(long + "_two"))
            let names = [first, second].flatMap { channel in
                [
                    channel.trigger(on: `Trigger Tests`.Fixtures.Order.self).name,
                    channel.function(on: `Trigger Tests`.Fixtures.Order.self).name,
                ]
            }
            #expect(names.allSatisfy { $0.utf8.count <= 63 })
            #expect(Set(names).count == 4)
            #expect(channel.trigger(on: `Trigger Tests`.Fixtures.Order.self).name == "orders_order_changes_trigger")
        }

        @Test func `tearing down drops the trigger before the function`() throws {
            let statements = try channel.uninstall(on: `Trigger Tests`.Fixtures.Order.self).map { try PostgreSQL().render($0.query).sql }
            #expect(
                statements == [
                    #"DROP TRIGGER IF EXISTS "orders_order_changes_trigger" ON "orders""#,
                    #"DROP FUNCTION IF EXISTS "orders_order_changes_notify"()"#,
                ]
            )
        }
    }
}

extension `Notification Tests` {
    @Suite struct `Notification change payloads` {
        typealias Event = Fixtures.Event

        let channel: PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Event>>

        init() throws {
            channel = PostgreSQL.Notification.Channel(changes: try PostgreSQL.Identifier("events"))
        }

        @Test func `a change decodes a row_to_json row with a zoned timestamp`() throws {
            let change = try channel.decode(
                #"""
                {"operation" : "UPDATE", "new" : {"id":1,"title":"Launch","happenedAt":"2026-01-01T01:00:00.25+01:00","reference":"0190b8a4-8a4e-7d2e-9f1c-3b2a1d0e4f5a","payload":"\\x01ff","isPublic":true,"weight":null}, "old" : null}
                """#
            )
            #expect(
                change
                    == PostgreSQL.Notification.Change(
                        operation: .update,
                        new: Event(
                            id: 1,
                            title: "Launch",
                            happenedAt: try Time.Instant(secondsSinceUnixEpoch: 1_767_225_600, nanosecondFraction: 250_000_000),
                            reference: try IETF.RFC.`9562`.UUID("0190b8a4-8a4e-7d2e-9f1c-3b2a1d0e4f5a"),
                            payload: [Byte(bitPattern: 0x01), Byte(bitPattern: 0xFF)],
                            isPublic: true,
                            weight: nil
                        ),
                        old: nil
                    )
            )
        }

        @Test func `negative offsets and whole seconds decode`() throws {
            let change = try channel.decode(
                #"""
                {"operation":"DELETE","new":null,"old":{"id":2,"title":"x","happenedAt":"2025-12-31T19:00:00-05:00","reference":null,"payload":"\\x","isPublic":false,"weight":1.5}}
                """#
            )
            #expect(change.old?.happenedAt == Time.Instant(secondsSinceUnixEpoch: 1_767_225_600))
            #expect(change.old?.payload == [Byte]())
            #expect(change.old?.weight == 1.5)
            #expect(change.new == nil)
        }

        @Test func `a payload without an operation is rejected`() throws {
            #expect(throws: ISO.`9075`.`3`.Error.self) {
                try channel.decode(#"{"new":null}"#)
            }
        }

        @Test func `notify encodes rows through row_to_json`() throws {
            let event = Event(
                id: 3,
                title: "Sent",
                happenedAt: Time.Instant(secondsSinceUnixEpoch: 0),
                reference: nil,
                payload: [],
                isPublic: true,
                weight: nil
            )
            let rendering = try PostgreSQL().render(channel.notify(PostgreSQL.Notification.Change(operation: .insert, new: event, old: nil)).query)
            #expect(rendering.sql.hasPrefix(#"SELECT pg_notify($1, json_build_object('operation', $2, 'new', (SELECT row_to_json("row") FROM (SELECT $3 AS "id""#))
            #expect(rendering.sql.hasSuffix(#") AS "row"), 'old', NULL)::text)"#))
            #expect(Array(rendering.values.prefix(4)) == [ISO.`9075`.`2`.Value.text("events"), .text("INSERT"), .int(3), .text("Sent")])
        }
    }
}
