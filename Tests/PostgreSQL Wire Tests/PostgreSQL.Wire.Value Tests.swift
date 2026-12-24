import Byte
import IETF_RFC_9562
import ISO_9075_2
import PostgreSQL_Wire
import Testing
import Time

@Suite
struct `PostgreSQL.Wire.Value Tests` {
    func row() throws -> [ISO.`9075`.`2`.Value] {
        let backend = try Capture.binary.messages().backend
        var columns: [PostgreSQL.Wire.Column] = []
        for message in backend {
            if case .columns(let described) = message { columns = described }
            if case .row(let values) = message {
                return try zip(columns, values).map { column, bytes in
                    try PostgreSQL.Wire.Value(kind: column.kind, format: column.format, bytes: bytes).value
                }
            }
        }
        return []
    }

    @Test
    func `the binary formats of a real server read as their values`() throws {
        let row = try row()
        #expect(row.count == 21)
        #expect(row[0] == .bool(true))
        #expect(row[1] == .int(7))
        #expect(row[2] == .int(70_000))
        #expect(row[3] == .int(9_000_000_000))
        #expect(row[4] == .int(26))
        #expect(row[5] == .double(1.5))
        #expect(row[6] == .double(2.25))
        #expect(row[7] == .decimal("-12345.678900"))
        #expect(row[8] == .decimal("0.00012"))
        #expect(row[9] == .blob([Byte(bitPattern: 0x00), Byte(bitPattern: 0xFF)]))
        #expect(row[10] == .timestamp(Time.Instant(secondsSinceUnixEpoch: 1_709_164_800)))
        #expect(row[11] == .timestamp(try Time.Instant(secondsSinceUnixEpoch: 1_709_210_096, nanosecondFraction: 789_012_000)))
        #expect(row[12] == .timestamp(try Time.Instant(secondsSinceUnixEpoch: 946_684_799, nanosecondFraction: 500_000_000)))
        #expect(row[13] == .uuid(try IETF.RFC.`9562`.UUID("0b6f5a52-6e0c-4c5f-9a61-1d2f0e7a3b44")))
        #expect(row[14] == .json([Byte](utf8: "{\"a\":1}")))
        #expect(row[15] == .json([Byte](utf8: "{\"a\": 1}")))
        #expect(row[16] == .array([.int(1), .int(2), .null], of: .int))
        #expect(row[17] == .array([.text("x"), .text("y\"z")], of: .text))
        #expect(row[18] == .text("plain"))
        #expect(row[19] == .null)
        #expect(row[20] == .decimal("NaN"))
    }

    @Test(arguments: [
        ISO.`9075`.`2`.Value.null,
        .bool(false),
        .int(-42),
        .double(-0.5),
        .text("héllo"),
        .blob([Byte(bitPattern: 1), Byte(bitPattern: 2)]),
        .json([Byte](utf8: "[1]")),
        .decimal("-1.50"),
    ])
    func `a bound value reads back as itself`(value: ISO.`9075`.`2`.Value) throws {
        #expect(try PostgreSQL.Wire.Value(value).value == value)
    }

    @Test
    func `a timestamp binds as microseconds since 2000 in timestamptz`() throws {
        let instant = try Time.Instant(secondsSinceUnixEpoch: 946_684_801, nanosecondFraction: 2_000)
        let value = try PostgreSQL.Wire.Value(.timestamp(instant))
        #expect(value.kind == .timestamptz)
        #expect(value.bytes == [0, 0, 0, 0, 0, 0x0F, 0x42, 0x42].map(Byte.init(bitPattern:)))
        #expect(try value.value == .timestamp(instant))
    }

    @Test
    func `a UUID binds as its 16 bytes`() throws {
        let uuid = try IETF.RFC.`9562`.UUID("0b6f5a52-6e0c-4c5f-9a61-1d2f0e7a3b44")
        let value = try PostgreSQL.Wire.Value(.uuid(uuid))
        #expect(value.bytes?.count == 16)
        #expect(try value.value == .uuid(uuid))
    }

    @Test
    func `an array binds in binary and reads back as an array`() throws {
        let value = try PostgreSQL.Wire.Value(.array([.int(1), .int(2)], of: .int))
        #expect(value.kind == PostgreSQL.Wire.Kind.Array.int8)
        #expect(try value.value == .array([.int(1), .int(2)], of: .int))
        #expect(try PostgreSQL.Wire.Value(.array([], of: .text)).value == .array([], of: .text))
    }

    @Test
    func `an array keeps its NULL elements both ways`() throws {
        let array = ISO.`9075`.`2`.Value.array([.int(1), .null, .int(3)], of: .int)
        #expect(try PostgreSQL.Wire.Value(array).value == array)
    }

    @Test
    func `an array of another kind or of numeric is refused`() {
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL.Wire.Value(.array([.int(1), .text("2")], of: .int)) }
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL.Wire.Value(.array([], of: .decimal)) }
    }

    @Test(arguments: ["1", "-1.5", ".5", "1e10", "+2.5E-3", "NaN", "Infinity", "-Infinity"])
    func `a decimal literal binds`(digits: String) throws {
        #expect(try PostgreSQL.Wire.Value(.decimal(digits)).format == .text)
    }

    @Test(arguments: ["", "1.2.3", "e5", "1e", "one", "--1"])
    func `a text that is not a decimal is refused`(digits: String) {
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL.Wire.Value(.decimal(digits)) }
    }

    @Test
    func `a value in text reads by its type`() throws {
        #expect(try PostgreSQL.Wire.Value(kind: .int8, format: .text, bytes: [Byte](utf8: "42")).value == .int(42))
        #expect(try PostgreSQL.Wire.Value(kind: .bool, format: .text, bytes: [Byte](utf8: "t")).value == .bool(true))
        #expect(try PostgreSQL.Wire.Value(kind: .numeric, format: .text, bytes: [Byte](utf8: "1.5")).value == .decimal("1.5"))
        #expect(try PostgreSQL.Wire.Value(kind: .varchar, format: .text, bytes: [Byte](utf8: "v")).value == .text("v"))
    }
}
