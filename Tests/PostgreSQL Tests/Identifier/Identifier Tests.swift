import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Identifier Tests` {}

extension `Identifier Tests` {
    @Suite struct `A name in PostgreSQL` {
        @Test func `has 1 to 63 bytes`() throws {
            #expect(try PostgreSQL.Identifier("a").text == "a")
            let longest = String(repeating: "é", count: 31) + "a"
            #expect(try PostgreSQL.Identifier(longest).text == longest)
            #expect(throws: PostgreSQL.Identifier.Error.empty) { try PostgreSQL.Identifier("") }
            #expect(throws: PostgreSQL.Identifier.Error.long(longest + "b")) { try PostgreSQL.Identifier(longest + "b") }
        }

        @Test func `holds any character but U+0000`() throws {
            #expect(try PostgreSQL.Identifier("it's \"quoted\"").text == "it's \"quoted\"")
            #expect(throws: PostgreSQL.Identifier.Error.null("a\u{0}")) { try PostgreSQL.Identifier("a\u{0}") }
        }

        @Test func `says why a name is refused`() {
            #expect(PostgreSQL.Identifier.Error.empty.description == "a name in PostgreSQL has at least one byte")
            #expect(PostgreSQL.Identifier.Error.long("abc").description == "PostgreSQL keeps 63 bytes of a name, and this one is longer: abc")
            #expect(PostgreSQL.Identifier.Error.null("abc").description == "a name in PostgreSQL cannot hold the character U+0000: abc")
        }
    }

    @Suite struct `A generated name` {
        @Table("aééééééééééééééééééééééééééé")
        struct Accented {
            let id: Int
        }

        @Table("nul\u{0}l")
        struct Null {
            let id: Int
        }

        @Test func `that is too long keeps whole characters and ends in a digest of all of it`() throws {
            typealias Change = PostgreSQL.Notification.Change<`Trigger Tests`.Fixtures.Order>
            let channel = PostgreSQL.Notification.Channel<Change>(changes: try PostgreSQL.Identifier(String(repeating: "c", count: 60)))
            #expect(channel.function(on: `Trigger Tests`.Fixtures.Order.self).name == "orders_ccccccccccccccccccccccccccccccccccccccccccccccc_d2c0a66b")
            let accented = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Accented>>(changes: try PostgreSQL.Identifier("changes"))
            #expect(accented.function(on: Accented.self).name == "aéééééééééééééééééééééééééé_cc2dd18e")
        }

        @Test func `drops the character U+0000`() throws {
            let channel = PostgreSQL.Notification.Channel<PostgreSQL.Notification.Change<Null>>(changes: try PostgreSQL.Identifier("changes"))
            #expect(channel.function(on: Null.self).name == "null_changes_notify_3d3f2026")
        }
    }
}
