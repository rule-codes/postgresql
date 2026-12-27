import Byte
import IETF_RFC_9562
import ISO_9075_2
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing
import Time

@Table("readings")
private struct Reading {
    let first: String
    let second: String
    let third: String
}

@Suite struct `JSON Row Tests` {
    static func array(_ text: String) throws -> [String?] {
        let json = PostgreSQL.JSONB(["first": text]).parameter
        guard case .json(let bytes) = json else { return [] }
        var row = try PostgreSQL.JSON.Row(String(decoding: bytes.map(\.underlying), as: UTF8.self), as: Reading.self)
        return try PostgreSQL.Array<String?>(decoder: &row).elements
    }
}

extension `JSON Row Tests` {
    @Suite struct `An array read from its text` {
        @Test func `has its elements, quoted or not, and tells the word NULL from null`() throws {
            #expect(try `JSON Row Tests`.array("{}") == [])
            #expect(try `JSON Row Tests`.array(#"{a,"b,c",NULL,null,"NULL"}"#) == ["a", "b,c", nil, nil, "NULL"])
            #expect(try `JSON Row Tests`.array(#"{"a\"b\\c",""}"#) == [#"a"b\c"#, ""])
        }

        @Test func `keeps an accent and a joiner that stand after a mark of the format`() throws {
            #expect(try `JSON Row Tests`.array("{\"\u{301}a\",b,\u{301}c}") == ["\u{301}a", "b", "\u{301}c"])
            #expect(try `JSON Row Tests`.array("{\"a\\\"\u{200D}b\"}") == ["a\"\u{200D}b"])
            #expect(try `JSON Row Tests`.array(#"{"a\éb\c"}"#) == ["aébc"])
        }

        @Test(arguments: ["", "{", "a}", "{a", "{{1},{2}}", #"{"a}"#, #"{"a"b}"#, #"{"a\}"#])
        func `is refused when its text is no array of one dimension`(text: String) {
            #expect(throws: SQL.Query.Decoding.Error.self) { try `JSON Row Tests`.array(text) }
        }
    }
}

extension `JSON Row Tests` {
    @Suite struct `A row read from a JSON object` {
        @Test func `reads each column in the order the table declares them`() throws {
            var row = try PostgreSQL.JSON.Row(#"{"third": true, "first": "\\x00ff", "second": 18446744073709551615}"#, as: Reading.self)
            #expect(try row.decode([Byte].self) == [0x00, 0xFF].map(Byte.init(bitPattern:)))
            #expect(try row.decode(UInt64.self) == .max)
            #expect(try row.decode(Bool.self) == true)
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(Bool.self) }
        }

        @Test func `reads a timestamp with its zone, and a date as its midnight`() throws {
            var row = try PostgreSQL.JSON.Row(
                #"{"first": "2026-01-02T03:04:05+02:00", "second": "2026-01-02T03:04:05-05", "third": "2026-01-02"}"#,
                as: Reading.self
            )
            #expect(try row.decode(Time.Instant.self) == Time.Instant(secondsSinceUnixEpoch: 1_767_315_845))
            #expect(try row.decode(Time.Instant.self) == Time.Instant(secondsSinceUnixEpoch: 1_767_341_045))
            #expect(try row.decode(Time.Instant.self) == Time.Instant(secondsSinceUnixEpoch: 1_767_312_000))
        }

        @Test(arguments: [("+05:30", 19_800), ("-04:56:02", -17_762), ("+00", 0), ("-15:59:59", -57_599)])
        func `reads an offset of hours, minutes and seconds`(offset: String, seconds: Int64) throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "2026-01-02 00:00:00\#(offset)"}"#, as: Reading.self)
            #expect(try row.decode(Time.Instant.self) == Time.Instant(secondsSinceUnixEpoch: 1_767_312_000 - seconds))
        }

        @Test(arguments: ["+", "+1:2:3:4", "+x", "+05:", "-9223372036854775807", "-2562047788015215:31"])
        func `refuses an offset that is none`(offset: String) throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "2026-01-02 00:00:00\#(offset)"}"#, as: Reading.self)
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(Time.Instant.self) }
        }

        @Test func `reads bytea of either case, and refuses half a byte and what is no digit`() throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "\\x09afAF90", "second": "\\x012", "third": "\\x+f"}"#, as: Reading.self)
            #expect(try row.decode([Byte].self) == [0x09, 0xAF, 0xAF, 0x90].map(Byte.init(bitPattern:)))
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode([Byte].self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode([Byte].self) }
        }

        @Test(arguments: ["/", ":", "@", "G", "`", "g"])
        func `refuses a bytea digit just outside 0-9, A-F and a-f`(digit: String) throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "\\x0\#(digit)", "second": "\\x\#(digit)0"}"#, as: Reading.self)
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode([Byte].self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode([Byte].self) }
        }

        @Test func `refuses what is no bytea and no timestamp, and reads an absent column as nil`() throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "00ff", "second": "soon"}"#, as: Reading.self)
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode([Byte].self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(Time.Instant.self) }
            #expect(try row.decode([Byte].self) == nil)
        }

        @Test func `reads an array as values of the kind of its first element that has one`() throws {
            var row = try PostgreSQL.JSON.Row(
                #"{"first": [null, true], "second": [1, "a", {"b": 2}], "third": [[null], [{"c": 3}]]}"#,
                as: Reading.self
            )
            #expect(try row.decode(ISO.`9075`.`2`.Value.self) == .array([.null, .bool(true)], of: .bool))
            #expect(
                try row.decode(ISO.`9075`.`2`.Value.self)
                    == .array([.decimal("1"), .text("a"), .json([Byte](utf8: #"{"b":2}"#))], of: .decimal)
            )
            #expect(
                try row.decode(ISO.`9075`.`2`.Value.self)
                    == .array([.array([.null], of: .text), .array([.json([Byte](utf8: #"{"c":3}"#))], of: .json)], of: .text)
            )
        }

        @Test func `reads a value that is no text and no array as its JSON`() throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": 5}"#, as: Reading.self)
            #expect(try row.decode(ISO.`9075`.`2`.Value.self) == .text("5"))
        }

        @Test func `is refused where the text holds no object`() {
            #expect(throws: SQL.Query.Decoding.Error.self) { try PostgreSQL.JSON.Row("{", as: Reading.self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try PostgreSQL.JSON.Row("[1]", as: Reading.self) }
        }

        @Test func `reads null as nil in each type`() throws {
            let empty = try PostgreSQL.JSON.Row(#"{"first": null}"#, as: Reading.self)
            var row = empty
            #expect(try row.decode(Time.Instant.self) == nil)
            #expect(try row.decode(IETF.RFC.`9562`.UUID.self) == nil)
            #expect(try row.decode(ISO.`9075`.`2`.Value.self) == nil)
            row = empty
            #expect(throws: SQL.Query.Decoding.Error.missingRequiredColumn) { try PostgreSQL.JSON.Text(decoder: &row) }
        }

        @Test func `refuses a value of another type, and a text that is no UUID`() throws {
            var row = try PostgreSQL.JSON.Row(#"{"first": "yes", "second": "none", "third": {}}"#, as: Reading.self)
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(Bool.self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(IETF.RFC.`9562`.UUID.self) }
            #expect(throws: SQL.Query.Decoding.Error.self) { try row.decode(Double.self) }
        }

        @Test func `reads a notification's payload written as JSON`() throws {
            let channel = PostgreSQL.Notification.Channel<[String: Int]>(json: try PostgreSQL.Identifier("counts"))
            #expect(try channel.decode(#"{"seats": 2}"#) == ["seats": 2])
            #expect(throws: ISO.`9075`.`3`.Error.self) { try channel.decode("none") }
        }
    }
}
