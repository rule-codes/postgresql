import Byte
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

@Suite struct `JSON Row Tests` {}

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

        @Test func `reads a notification's payload written as JSON`() throws {
            let channel = PostgreSQL.Notification.Channel<[String: Int]>(json: "counts")
            #expect(try channel.decode(#"{"seats": 2}"#) == ["seats": 2])
            #expect(throws: ISO.`9075`.`3`.Error.self) { try channel.decode("none") }
        }
    }
}
