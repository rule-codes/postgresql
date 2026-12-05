import Byte
import ISO_9075_Foundation
import PostgreSQL
import IETF_RFC_4122
import SQL
import SQL_Macros
import Testing
import Time

extension `Dialect Tests` {
    enum Fixtures {
        @Table("posts")
        struct Post {
            let id: Int
            var title = ""
            @Column(as: PostgreSQL.Array<String>.self)
            var tags: [String] = []
        }

        struct Settings: Codable, Equatable {
            var theme: String
            var isCompact: Bool
        }

        struct Text: SQL.Query.Decoder {
            var text: String?

            mutating func decode(_ columnType: [Byte].Type) throws(SQL.Query.Decoding.Error) -> [Byte]? { text.map { $0.utf8.map(Byte.init(bitPattern:)) } }
            mutating func decode(_ columnType: Double.Type) throws(SQL.Query.Decoding.Error) -> Double? { text.flatMap(Double.init) }
            mutating func decode(_ columnType: Int64.Type) throws(SQL.Query.Decoding.Error) -> Int64? { text.flatMap { Int64($0) } }
            mutating func decode(_ columnType: UInt64.Type) throws(SQL.Query.Decoding.Error) -> UInt64? { text.flatMap { UInt64($0) } }
            mutating func decode(_ columnType: String.Type) throws(SQL.Query.Decoding.Error) -> String? { text }
            mutating func decode(_ columnType: Bool.Type) throws(SQL.Query.Decoding.Error) -> Bool? { text.map { $0 == "t" } }
            mutating func decode(_ columnType: Time.Instant.Type) throws(SQL.Query.Decoding.Error) -> Time.Instant? { nil }
            mutating func decode(_ columnType: IETF.RFC.`4122`.UUID.Type) throws(SQL.Query.Decoding.Error) -> IETF.RFC.`4122`.UUID? { nil }
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `The PostgreSQL dialect` {
        @Test func `numbers its placeholders`() throws {
            let rendering = try PostgreSQL().render("SELECT \(ISO.`9075`.Value.int(1)), \(ISO.`9075`.Value.text("a"))")
            #expect(rendering == ISO.`9075`.Rendering(sql: "SELECT $1, $2", values: [.int(1), .text("a")]))
        }

        @Test func `inlines an instant as a UTC TIMESTAMPTZ`() throws {
            let instant = try Time.Instant(secondsSinceUnixEpoch: 1_767_225_600, nanosecondFraction: 250_000_000)
            #expect(try PostgreSQL().inline("\(ISO.`9075`.Value.timestamp(instant))") == "TIMESTAMPTZ '2026-01-01 00:00:00.250+00'")
        }

        @Test func `inlines bytes as BYTEA`() throws {
            #expect(try PostgreSQL().inline("\(ISO.`9075`.Value.blob([0x01, 0xAB].map(Byte.init(bitPattern:))))") == #"'\x01ab'::BYTEA"#)
        }

        @Test func `inlines array elements in the dialect`() throws {
            #expect(try PostgreSQL().inline("\(ISO.`9075`.Value.array([.blob([Byte(bitPattern: 0xFF)])], of: .blob))") == #"ARRAY['\xff'::BYTEA]::BYTEA[]"#)
        }

        @Test func `spells an absent primary key as DEFAULT`() {
            #expect(PostgreSQL().defaultPrimaryKey == "DEFAULT")
        }

        @Test func `leaves JSON booleans to the engine`() {
            #expect(PostgreSQL().jsonBooleanOpen.isEmpty)
            #expect(PostgreSQL().jsonBooleanClose.isEmpty)
        }

        @Test func `compares with IS NOT DISTINCT FROM`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Post.where { $0.title.is(Optional("Taxes")) }.query)
            #expect(rendering.sql.contains(#"("posts"."title") IS NOT DISTINCT FROM ($1)"#))
            #expect(rendering.values == [.text("Taxes")])
        }

        @Test func `inserts a draft without a key as DEFAULT`() throws {
            let rendering = try PostgreSQL().render(Fixtures.Post.insert { Fixtures.Post.Draft(title: "Hello") }.query)
            #expect(rendering.sql.hasSuffix("VALUES\n(DEFAULT, $1, $2)"))
            #expect(rendering.values == [.text("Hello"), .array([], of: .text)])
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `Data types` {
        @Test func `name the PostgreSQL types`() {
            #expect(Int.declaration.name == "BIGINT")
            #expect(Int32.declaration.name == "INTEGER")
            #expect(Int16.declaration.name == "SMALLINT")
            #expect(Double.declaration.name == "DOUBLE PRECISION")
            #expect(Float.declaration.name == "REAL")
            #expect(Bool.declaration.name == "BOOLEAN")
            #expect(String.declaration.name == "TEXT")
            #expect([Byte].declaration.name == "BYTEA")
            #expect(Time.Instant.declaration.name == "TIMESTAMPTZ")
            #expect(IETF.RFC.`4122`.UUID.declaration.name == "UUID")
            #expect(Optional<Int>.declaration.name == "BIGINT")
        }

        @Test func `cast renders CAST AS the type name`() throws {
            let fragment = Fixtures.Post.columns.id.cast(as: String.self).queryFragment
            #expect(try PostgreSQL().render(fragment).sql == #"CAST("posts"."id" AS TEXT)"#)
        }

        @Test func `an integer casts to double precision`() throws {
            #expect(try PostgreSQL().render(Fixtures.Post.columns.id.cast().queryFragment).sql == #"CAST("posts"."id" AS DOUBLE PRECISION)"#)
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `Arrays` {
        @Test func `bind their elements as one array value`() throws {
            let array = PostgreSQL.Array<String>(["a", "b"])
            #expect(array.queryBinding == .array([.text("a"), .text("b")], of: .text))
            #expect(try PostgreSQL().render(array.queryFragment) == ISO.`9075`.Rendering(sql: "$1", values: [.array([.text("a"), .text("b")], of: .text)]))
        }

        @Test func `bind empty with their element kind`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Array<Int>([]).queryFragment) == ISO.`9075`.Rendering(sql: "$1", values: [.array([], of: .int)]))
            #expect(PostgreSQL.Array<IETF.RFC.`4122`.UUID>([]).queryBinding == .array([], of: .uuid))
        }

        @Test func `inline empty with their element type`() throws {
            #expect(try PostgreSQL().inline("\(ISO.`9075`.Value.array([], of: .timestamp))") == "ARRAY[]::TIMESTAMPTZ[]")
        }

        @Test func `render a typed empty array`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Array<Int>.empty().queryFragment).sql == "ARRAY[]::BIGINT[]")
        }

        @Test func `construct an array from expressions`() throws {
            let rendering = try PostgreSQL().render(PostgreSQL.Array<Int>.of([1, 2]).queryFragment)
            #expect(rendering == ISO.`9075`.Rendering(sql: "ARRAY[$1, $2]", values: [.int(1), .int(2)]))
        }

        @Test func `decode the text format`() throws {
            var decoder = Fixtures.Text(text: #"{1,2,NULL,4}"#)
            let values = try PostgreSQL.Array<Int?>(decoder: &decoder)
            #expect(values.elements == [1, 2, nil, 4])
        }

        @Test func `decode quoted and escaped text elements`() throws {
            var decoder = Fixtures.Text(text: #"{plain,"with space","a \"quote\"","back\\slash",""}"#)
            let values = try PostgreSQL.Array<String>(decoder: &decoder)
            #expect(values.elements == ["plain", "with space", #"a "quote""#, #"back\slash"#, ""])
        }

        @Test func `decode booleans`() throws {
            var decoder = Fixtures.Text(text: "{t,f}")
            #expect(try PostgreSQL.Array<Bool>(decoder: &decoder).elements == [true, false])
        }

        @Test func `decode an empty array`() throws {
            var decoder = Fixtures.Text(text: "{}")
            #expect(try PostgreSQL.Array<String>(decoder: &decoder).elements == [])
        }

        @Test func `reject a multidimensional array`() throws {
            var decoder = Fixtures.Text(text: "{{1,2},{3,4}}")
            #expect(throws: SQL.Query.Decoding.Error.self) {
                try PostgreSQL.Array<Int>(decoder: &decoder)
            }
        }

        @Test func `reject a null element for a non-optional element type`() throws {
            var decoder = Fixtures.Text(text: "{1,NULL}")
            #expect(throws: SQL.Query.Decoding.Error.missingRequiredColumn) {
                try PostgreSQL.Array<Int>(decoder: &decoder)
            }
        }

        @Test func `bind as a table column`() throws {
            let rendering = try PostgreSQL().render(
                Fixtures.Post.insert { Fixtures.Post(id: 1, title: "Hello", tags: ["swift", "sql"]) }.query
            )
            #expect(rendering.values == [.int(1), .text("Hello"), .array([.text("swift"), .text("sql")], of: .text)])
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `JSONB` {
        @Test func `binds its value as JSON with sorted keys`() {
            let value = PostgreSQL.JSONB(queryOutput: Fixtures.Settings(theme: "dark", isCompact: true))
            #expect(value.queryBinding == .json(Array(#"{"isCompact":true,"theme":"dark"}"#.utf8).map(Byte.init(bitPattern:))))
        }

        @Test func `decodes its value from JSON text`() throws {
            var decoder = Fixtures.Text(text: #"{"theme":"light","isCompact":false}"#)
            let value = try PostgreSQL.JSONB<Fixtures.Settings>(decoder: &decoder)
            #expect(value.queryOutput == Fixtures.Settings(theme: "light", isCompact: false))
        }

        @Test func `reports malformed JSON as corrupted data`() throws {
            var decoder = Fixtures.Text(text: "{")
            #expect(throws: SQL.Query.Decoding.Error.self) {
                try PostgreSQL.JSONB<Fixtures.Settings>(decoder: &decoder)
            }
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `Isolation levels` {
        @Test func `begin a transaction at their level`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Isolation.serializable.begin).sql == "BEGIN ISOLATION LEVEL SERIALIZABLE")
            #expect(try PostgreSQL().render(PostgreSQL.Isolation.readCommitted.begin).sql == "BEGIN ISOLATION LEVEL READ COMMITTED")
        }
    }
}

extension `Dialect Tests` {
    @Suite struct `Collations` {
        @Test func `quote their names`() throws {
            let fragment = Fixtures.Post.columns.title.collate(PostgreSQL.Collation.c).queryFragment
            #expect(try PostgreSQL().render(fragment).sql == #""posts"."title" COLLATE "C""#)
        }
    }
}
