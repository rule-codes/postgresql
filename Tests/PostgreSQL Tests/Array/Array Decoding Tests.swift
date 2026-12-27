import Byte
import IETF_RFC_9562
import ISO_9075_2
import PostgreSQL_SQL
import SQL
import Testing
import Time

private struct Column {
    let value: ISO.`9075`.`2`.Value?
}

extension Column: SQL.Query.Decoder {
    mutating func decode(_ columnType: [Byte].Type) throws(SQL.Query.Decoding.Error) -> [Byte]? { nil }
    mutating func decode(_ columnType: Double.Type) throws(SQL.Query.Decoding.Error) -> Double? { nil }
    mutating func decode(_ columnType: Int64.Type) throws(SQL.Query.Decoding.Error) -> Int64? { nil }
    mutating func decode(_ columnType: String.Type) throws(SQL.Query.Decoding.Error) -> String? { nil }
    mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? { nil }
    mutating func decode(_ columnType: IETF.RFC.`9562`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`9562`.UUID? { nil }
    mutating func decode(_ columnType: ISO.`9075`.`2`.Value.Type) throws(SQL.Query.Decoding.Error) -> ISO.`9075`.`2`.Value? { value }
}

@Suite struct `Array Decoding Tests` {
    func read<Element>(_ value: ISO.`9075`.`2`.Value?, as _: Element.Type) throws(SQL.Query.Decoding.Error) -> [Element.QueryOutput]
    where Element: SQL.Query.Bindable & SQL.Query.Decodable {
        var column = Column(value: value)
        return try PostgreSQL.Array<Element>(decoder: &column).elements
    }

    let uuid = IETF.RFC.`9562`.UUID.nil

    @Test func `a number is read from each value that holds one`() throws {
        #expect(try read(.array([.double(1.5), .int(2), .decimal("2.5"), .text("3.5")], of: .double), as: Double.self) == [1.5, 2, 2.5, 3.5])
        #expect(try read(.array([.int(4), .bool(true), .bool(false), .decimal("5"), .text("6")], of: .int), as: Int.self) == [4, 1, 0, 5, 6])
        #expect(try read(.text("{t,true,f,false}"), as: Bool.self) == [true, true, false, false])
    }

    @Test func `the numbers that are no number are read by PostgreSQL's names`() throws {
        let values = try read(.text("{Infinity,-Infinity,NaN}"), as: Double.self)
        #expect(values.prefix(2) == [.infinity, -.infinity])
        #expect(values.last?.isNaN == true)
    }

    @Test func `a text is read from each value that has one`() throws {
        let values: [ISO.`9075`.`2`.Value] = [.text("a"), .decimal("1.50"), .json([Byte](utf8: "[1]")), .uuid(uuid)]
        #expect(try read(.array(values, of: .text), as: String.self) == ["a", "1.50", "[1]", "00000000-0000-0000-0000-000000000000"])
    }

    @Test func `bytes, an instant and a UUID are read from their own value and from text`() throws {
        let bytes = [Byte](utf8: "[1]")
        #expect(try read(.array([.blob(bytes), .json(bytes), .text(#"\x5b315d"#)], of: .blob), as: [Byte].self) == [bytes, bytes, bytes])
        let instant = Time.Instant(secondsSinceUnixEpoch: 0)
        #expect(try read(.array([.timestamp(instant), .text("1970-01-01 01:00:00+01")], of: .timestamp), as: Time.Instant.self) == [instant, instant])
        #expect(try read(.array([.uuid(uuid), .text("00000000-0000-0000-0000-000000000000")], of: .uuid), as: IETF.RFC.`9562`.UUID.self) == [uuid, uuid])
    }

    @Test func `a value of another kind is refused`() {
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.bool(true)], of: .bool), as: [Byte].self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.bool(true)], of: .bool), as: Double.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.double(1)], of: .double), as: Int.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.int(1)], of: .int), as: String.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.int(1)], of: .int), as: Time.Instant.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.int(1)], of: .int), as: IETF.RFC.`9562`.UUID.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.text("{many}"), as: Double.self) }
    }

    @Test func `null is an element only where the element may be null`() throws {
        #expect(try read(.array([.null, .int(1)], of: .int), as: Int?.self) == [nil, 1])
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.null], of: .int), as: Int.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.text("{NULL}"), as: PostgreSQL.Array<Int>.self) }
    }

    @Test func `what is no array of one dimension is refused`() {
        #expect(throws: SQL.Query.Decoding.Error.missingRequiredColumn) { try read(nil, as: Int.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.int(1), as: Int.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.array([.int(1)], of: .int)], of: .int), as: Int.self) }
        #expect(throws: SQL.Query.Decoding.Error.self) { try read(.array([.array([.int(1)], of: .int)], of: .int), as: PostgreSQL.Array<Int>.self) }
    }
}
