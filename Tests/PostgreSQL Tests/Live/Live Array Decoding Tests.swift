#if Socket && !os(Windows)
    import Byte
    import IETF_RFC_9562
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing
    import Time

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: []))
        struct `Live array decoding` {
            func read<Element: SQL.Query.Bindable & SQL.Query.Decodable>(
                _ sql: ISO.`9075`.`2`.Fragment,
                as _: Element.Type
            ) async throws -> [Element.QueryOutput] where Element.QueryOutput: Sendable {
                try await Fixtures.value(of: SQL.Expression(sql, as: PostgreSQL.Array<Element>.self))
            }

            @Test func `bytea elements are read from the binary form and from the text form`() async throws {
                let bytes = [0x00, 0xFF].map(Byte.init(bitPattern:))
                #expect(try await read(#"ARRAY['\x00ff']::bytea[]"#, as: [Byte].self) == [bytes])
                #expect(try await read(#"CAST('{"\\x00ff"}' AS text)"#, as: [Byte].self) == [bytes])
                await #expect(throws: (any Swift.Error).self) { try await read(#"CAST('{"\\x0"}' AS text)"#, as: [Byte].self) }
                await #expect(throws: (any Swift.Error).self) { try await read(#"CAST('{"\\xzz"}' AS text)"#, as: [Byte].self) }
            }

            @Test func `an unsigned element refuses a negative number`() async throws {
                #expect(try await read("ARRAY[1, 2]::bigint[]", as: UInt64.self) == [1, 2])
                await #expect(throws: (any Swift.Error).self) { try await read("ARRAY[-1]::bigint[]", as: UInt64.self) }
            }

            @Test func `boolean, json, time and UUID elements are read`() async throws {
                #expect(try await read("ARRAY[true, false]", as: Bool.self) == [true, false])
                #expect(try await read(#"ARRAY['[2]']::jsonb[]"#, as: String.self) == ["[2]"])
                let instant = try Time.Instant(secondsSinceUnixEpoch: 1_767_323_045, nanosecondFraction: 0)
                #expect(try await read("ARRAY['2026-01-02 03:04:05+00']::timestamptz[]", as: Time.Instant.self) == [instant])
                #expect(try await read(#"CAST('{"2026-01-02 03:04:05+00","2026-01-02T03:04:05+00"}' AS text)"#, as: Time.Instant.self) == [instant, instant])
                await #expect(throws: (any Swift.Error).self) { try await read("CAST('{soon}' AS text)", as: Time.Instant.self) }
                let uuid = "0190b8a4-8a4e-7d2e-9f1c-3b2a1d0e4f5a"
                let expected = try IETF.RFC.`9562`.UUID(uuid)
                #expect(try await read("ARRAY['\(raw: uuid)']::uuid[]", as: IETF.RFC.`9562`.UUID.self) == [expected])
                #expect(try await read("CAST('{\(raw: uuid)}' AS text)", as: IETF.RFC.`9562`.UUID.self) == [expected])
                await #expect(throws: (any Swift.Error).self) { try await read("CAST('{none}' AS text)", as: IETF.RFC.`9562`.UUID.self) }
            }

            @Test func `an element that is itself an array is read from its text`() async throws {
                #expect(try await read(#"CAST('{"{1,2}"}' AS text)"#, as: PostgreSQL.Array<Int>.self) == [[1, 2]])
            }

            @Test func `text that is no array of one dimension is refused`() async throws {
                for text in ["1", "{1", "{{1}}", #"{"a"b}"#, #"{"a"#, #"{"a\"#] {
                    await #expect(throws: (any Swift.Error).self, "\(text)") {
                        try await read("\(text: text)::text", as: String.self)
                    }
                }
            }

            @Test func `an array written as a literal is bound and measured`() async throws {
                let letters: PostgreSQL.Array<String> = ["a", "b"]
                #expect(try await Fixtures.value(of: letters.lower()) == 1)
                #expect(try await Fixtures.value(of: letters.dimensions()) == "[1:2]")
                #expect(try await Fixtures.value(of: letters.joined(separator: ",", null: "-")) == "a,b")
            }

            @Test func `a value is compared with all and with some elements of an array`() async throws {
                let numbers: PostgreSQL.Array<Int> = [1, 2]
                #expect(try await Fixtures.value(of: 3.gt(.all(numbers))) == true)
                #expect(try await Fixtures.value(of: 2.gt(.all(numbers))) == false)
                #expect(try await Fixtures.value(of: 2.eq(.some(numbers))) == true)
                #expect(try await Fixtures.value(of: 3.eq(.some(numbers))) == false)
            }
        }
    }
#endif
