import Byte
import IETF_RFC_9562
import ISO_9075_2
import PostgreSQL_SQL
import Testing
import Time

@Suite struct `Dialect Tests` {
    @Test func `an array literal names the type of its elements`() throws {
        let uuid = IETF.RFC.`9562`.UUID.nil
        let literals: [(ISO.`9075`.`2`.Value, String)] = [
            (.array([.bool(true)], of: .bool), "ARRAY[TRUE]::BOOLEAN[]"),
            (.array([.int(1), .null], of: .int), "ARRAY[1, NULL]::BIGINT[]"),
            (.array([.double(1.5)], of: .double), "ARRAY[1.5]::DOUBLE PRECISION[]"),
            (.array([.text("it's")], of: .text), "ARRAY['it''s']::TEXT[]"),
            (.array([.blob([0x00, 0xAF].map(Byte.init(bitPattern:)))], of: .blob), #"ARRAY['\x00af'::BYTEA]::BYTEA[]"#),
            (.array([], of: .timestamp), "ARRAY[]::TIMESTAMPTZ[]"),
            (.array([.uuid(uuid)], of: .uuid), "ARRAY['00000000-0000-0000-0000-000000000000']::UUID[]"),
            (.array([.decimal("1.50")], of: .decimal), "ARRAY[1.50]::NUMERIC[]"),
            (.array([.json([Byte](utf8: "[1]"))], of: .json), "ARRAY['[1]']::JSONB[]"),
        ]
        for (value, literal) in literals {
            #expect(try PostgreSQL().literal(value) == literal)
        }
    }

    @Test func `an instant is a literal with its zone`() throws {
        #expect(try PostgreSQL().literal(.timestamp(Time.Instant(secondsSinceUnixEpoch: 0))) == "TIMESTAMPTZ '1970-01-01 00:00:00.000+00'")
    }

    @Test func `a transaction begins at the level asked for`() throws {
        let statements = try PostgreSQL.Isolation.allCases.map { try PostgreSQL().render($0.begin).sql }
        #expect(
            statements == [
                "BEGIN ISOLATION LEVEL READ UNCOMMITTED",
                "BEGIN ISOLATION LEVEL READ COMMITTED",
                "BEGIN ISOLATION LEVEL REPEATABLE READ",
                "BEGIN ISOLATION LEVEL SERIALIZABLE",
            ]
        )
    }
}
