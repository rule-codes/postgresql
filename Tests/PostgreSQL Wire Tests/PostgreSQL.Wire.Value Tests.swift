import Byte
import IETF_RFC_9562
import ISO_9075_2
import Testing
import Time

@testable import PostgreSQL_Wire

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
    func `a length is refused from the first one that 32 signed bits cannot say`() throws {
        #expect(try PostgreSQL.Wire.Value.length(2_147_483_647) == .max)
        #expect(throws: ISO.`9075`.`2`.Value.Failure("a length of 2147483648 is more than a PostgreSQL value holds")) {
            try PostgreSQL.Wire.Value.length(2_147_483_648)
        }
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
    func `an array says in its header whether it holds a NULL`() throws {
        let with = try #require(try PostgreSQL.Wire.Value(.array([.bool(true), .null], of: .bool)).bytes)
        let without = try #require(try PostgreSQL.Wire.Value(.array([.bool(true)], of: .bool)).bytes)
        #expect(with[4..<8].map(\.bitPattern) == [0, 0, 0, 1])
        #expect(without[4..<8].map(\.bitPattern) == [0, 0, 0, 0])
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

    typealias Kind = PostgreSQL.Wire.Kind

    static func bytes(_ hex: String) -> [Byte] { Capture.bytes(hex: hex.filter { $0 != " " }) }

    static func read(_ kind: Kind, _ hex: String) throws(ISO.`9075`.`2`.Value.Failure) -> ISO.`9075`.`2`.Value {
        try PostgreSQL.Wire.Value(kind: kind, format: .binary, bytes: bytes(hex)).value
    }

    @Test(arguments: [
        ("0000000000000000", "0"),
        ("0000000000000002", "0.00"),
        ("0001000000000000 0007", "7"),
        ("0002000100000000 000c0022", "120034"),
        ("0001000200000000 0001", "100000000"),
        ("0001ffff00000004 0001", "0.0001"),
        ("0001fffe00000008 270f", "0.00009999"),
        ("0002000040000002 00011388", "-1.50"),
        ("00000000c0000000", "NaN"),
        ("00000000d0000000", "Infinity"),
        ("00000000f0000000", "-Infinity"),
    ])
    func `a numeric reads as its decimal`(hex: String, digits: String) throws {
        #expect(try Self.read(.numeric, hex) == .decimal(digits))
    }

    @Test(arguments: [
        (Kind.numeric, "0002000000000000 00012710", "a numeric group of 10000"),
        (.numeric, "0002000000000000 0001ffff", "a numeric group of -1"),
        (.numeric, "ffff000000000000", "a numeric of -1 groups"),
        (.numeric, "0000000011110000", "the numeric sign 4369"),
        (.uuid, "0011", "a UUID"),
        (.jsonb, "027b7d", "a jsonb version other than 1"),
        (.bool, "0101", "1 bytes after the end of the message"),
        (Kind.Array.int4, "ffffffff 00000000 00000017", "an array of -1 dimensions"),
        (Kind.Array.int4, "00000007 00000000 00000017", "an array of 7 dimensions"),
        (Kind.Array.int4, "00000001 00000000 00000017 ffffffff 00000001", "an array dimension of -1"),
        (.tsvector, "ffffffff", "a tsvector of -1 lexemes"),
        (.tsquery, "ffffffff", "a tsquery of -1 items"),
        (.tsquery, "00000001 0201", "a tsquery operator without its operands"),
        (.tsquery, "00000001 0209", "the tsquery operator 9"),
        (.tsquery, "00000001 03", "the tsquery item type 3"),
        (.tsquery, "00000002 0100006100", "a tsquery of 1 items too many"),
    ])
    func `a malformed binary value is refused, and says what is wrong`(kind: Kind, hex: String, reason: String) {
        let failure = ISO.`9075`.`2`.Value.Failure("the binary \(kind.oid) of \(Self.bytes(hex).count) bytes: \(reason)")
        #expect(throws: failure) { try Self.read(kind, hex) }
    }

    @Test
    func `an array with a malformed element is refused`() {
        let header = "00000001 00000000 00000b86 00000001 00000001"
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try Self.read(Kind.Array.uuid, header + "000000020011") }
    }

    @Test
    func `an array of two dimensions reads as an array of arrays, and one of six is the deepest`() throws {
        let square =
            "00000002 00000000 00000017 0000000200000001 0000000100000001 0000000400000005 0000000400000006"
        #expect(try Self.read(Kind.Array.int4, square) == .array([.array([.int(5)], of: .int), .array([.int(6)], of: .int)], of: .int))
        let deep = "00000006 00000000 00000017" + String(repeating: "0000000100000001", count: 6) + "0000000400000005"
        var value = ISO.`9075`.`2`.Value.int(5)
        for _ in 0..<6 { value = .array([value], of: .int) }
        #expect(try Self.read(Kind.Array.int4, deep) == value)
    }

    @Test(arguments: [
        (Kind.Array.bool, ISO.`9075`.`2`.Value.Kind.bool),
        (Kind.Array.oid, .int),
        (Kind.Array.float4, .double),
        (Kind.Array.numeric, .decimal),
        (Kind.Array.bytea, .blob),
        (Kind.Array.date, .timestamp),
        (Kind.Array.uuid, .uuid),
        (Kind.Array.jsonb, .json),
        (Kind.Array.varchar, .text),
    ])
    func `an empty array reads with the kind of its elements`(array: Kind, kind: ISO.`9075`.`2`.Value.Kind) throws {
        #expect(try Self.read(array, "00000000 00000000 00000000") == .array([], of: kind))
    }

    @Test
    func `each element kind has its array kind and back`() {
        #expect(Kind.Array.of(.int8) == Kind.Array.int8)
        #expect(Kind.Array.element(of: Kind.Array.int8) == .int8)
        #expect(Kind.Array.of(.interval) == nil)
    }

    @Test(arguments: [
        ISO.`9075`.`2`.Value.array([.bool(true)], of: .bool),
        .array([.double(0.5)], of: .double),
        .array([.text("a")], of: .text),
        .array([.blob([Byte(bitPattern: 1)])], of: .blob),
        .array([.timestamp(Time.Instant(secondsSinceUnixEpoch: 0))], of: .timestamp),
    ])
    func `an array of each kind that binds reads back as itself`(value: ISO.`9075`.`2`.Value) throws {
        #expect(try PostgreSQL.Wire.Value(value).value == value)
    }

    @Test
    func `an invalid value throws its failure when it binds`() {
        let failure = ISO.`9075`.`2`.Value.Failure("a")
        #expect(throws: failure) { try PostgreSQL.Wire.Value(.invalid(failure)) }
    }

    @Test(arguments: [
        ("00000000", ""),
        ("00000001 0100006100", "'a'"),
        ("00000001 010f016100", "'a':*ABCD"),
        ("00000001 0104006100", "'a':B"),
        ("00000001 0102006100", "'a':C"),
        ("00000001 010000615c2700", #"'a\\'''"#),
        ("00000002 0201 0100006100", "!'a'"),
        ("00000003 0201 0201 0100006100", "!!'a'"),
        ("00000003 0202 0100006200 0100006100", "'a' & 'b'"),
        ("00000003 0203 0100006200 0100006100", "'a' | 'b'"),
        ("00000003 02040001 0100006200 0100006100", "'a' <-> 'b'"),
        ("00000003 02040002 0100006200 0100006100", "'a' <2> 'b'"),
        ("00000004 0201 0202 0100006200 0100006100", "!( 'a' & 'b' )"),
        ("00000005 0202 0100006300 0203 0100006200 0100006100", "( 'a' | 'b' ) & 'c'"),
        ("00000005 0202 0202 0100006300 0100006200 0100006100", "'a' & ( 'b' & 'c' )"),
        ("00000005 0202 0100006300 0202 0100006200 0100006100", "'a' & 'b' & 'c'"),
    ])
    func `a tsquery reads as the text PostgreSQL writes`(hex: String, text: String) throws {
        #expect(try Self.read(.tsquery, hex) == .text(text))
    }

    @Test
    func `a tsvector reads with its positions and weights`() throws {
        let hex = "00000002 6100 0004 c001 8002 4003 0004 6200 0000"
        #expect(try Self.read(.tsvector, hex) == .text("'a':1A,2B,3C,4 'b'"))
    }

    static let epoch: Int64 = 946_684_800

    @Test(arguments: [Int64.max, Int64.min, epoch + 9_223_372_036_855, epoch - 9_223_372_036_855])
    func `an instant outside the range of timestamptz is refused when it binds`(seconds: Int64) {
        let failure = ISO.`9075`.`2`.Value.Failure("the instant \(seconds) seconds from 1970 is outside the range of a timestamptz")
        #expect(throws: failure) { try PostgreSQL.Wire.Value(.timestamp(Time.Instant(secondsSinceUnixEpoch: seconds))) }
    }

    @Test
    func `the last microsecond of timestamptz binds, and the next is refused`() throws {
        let second = Self.epoch + 9_223_372_036_854
        let last = try Time.Instant(secondsSinceUnixEpoch: second, nanosecondFraction: 775_807_000)
        #expect(try PostgreSQL.Wire.Value(.timestamp(last)).value == .timestamp(last))
        let next = try Time.Instant(secondsSinceUnixEpoch: second, nanosecondFraction: 775_808_000)
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL.Wire.Value(.timestamp(next)) }
    }

    @Test
    func `an instant before 2000 binds and reads back as itself`() throws {
        for instant in [
            Time.Instant(secondsSinceUnixEpoch: Self.epoch - 9_223_372_036_854),
            Time.Instant(secondsSinceUnixEpoch: Self.epoch - 1),
            try Time.Instant(secondsSinceUnixEpoch: Self.epoch - 1, nanosecondFraction: 999_999_000),
        ] {
            #expect(try PostgreSQL.Wire.Value(.timestamp(instant)).value == .timestamp(instant))
        }
    }

    @Test
    func `the first and the last timestamp and the first date of the protocol read as instants`() throws {
        let last = try Time.Instant(secondsSinceUnixEpoch: Self.epoch + 9_223_372_036_854, nanosecondFraction: 775_807_000)
        #expect(try Self.read(.timestamptz, "7fffffffffffffff") == .timestamp(last))
        let first = try Time.Instant(secondsSinceUnixEpoch: Self.epoch - 9_223_372_036_855, nanosecondFraction: 224_192_000)
        #expect(try Self.read(.timestamptz, "8000000000000000") == .timestamp(first))
        let day = Time.Instant(secondsSinceUnixEpoch: Self.epoch - 2_147_483_648 * 86_400)
        #expect(try Self.read(.date, "80000000") == .timestamp(day))
    }

    static func text(_ kind: Kind, _ text: String) throws(ISO.`9075`.`2`.Value.Failure) -> ISO.`9075`.`2`.Value {
        try PostgreSQL.Wire.Value(kind: kind, format: .text, bytes: [Byte](utf8: text)).value
    }

    @Test(arguments: [(Kind.bool, "a bool"), (.int4, "an integer"), (.uuid, "a UUID")])
    func `a value in text that is not of its type is refused`(kind: Kind, name: String) {
        #expect(throws: ISO.`9075`.`2`.Value.Failure("x is not \(name)")) { try Self.text(kind, "x") }
    }

    @Test
    func `a bool, a JSON document and a UUID in text read as their values`() throws {
        #expect(try Self.text(.bool, "f") == .bool(false))
        #expect(try Self.text(.jsonb, "[1]") == .json([Byte](utf8: "[1]")))
        let uuid = try Self.text(.uuid, "0b6f5a52-6e0c-4c5f-9a61-1d2f0e7a3b44")
        #expect(try PostgreSQL.Wire.Value(uuid).value == uuid)
    }

    @Test(arguments: ["+1", "1.", "1.5e+3", "1E3", "+Infinity"])
    func `each form of a decimal literal binds as it is written`(digits: String) throws {
        #expect(try PostgreSQL.Wire.Value(.decimal(digits)).bytes == [Byte](utf8: digits))
    }

    @Test(arguments: [".", "+", "1e+", "1x", "1.5x", "1e5x", "-NaN", "Infinityx", "1/", "1:"])
    func `a text near a decimal literal is refused`(digits: String) {
        #expect(throws: ISO.`9075`.`2`.Value.Failure("\(digits) is not a decimal")) { try PostgreSQL.Wire.Value(.decimal(digits)) }
    }
}
