#if Socket && !os(Windows)
    import Byte
    import IETF_RFC_4013
    import ISO_9075_3
    @testable import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Wire
    import Stream
    import Testing

    extension `Engine Tests` {
        @Suite struct `Bound values from renderings` {
            @Test func `carry the SQL and one value per binding`() throws {
                let rendering = try PostgreSQL().render(
                    "SELECT * FROM users WHERE id = \(ISO.`9075`.`2`.Value.int(42)) AND name = \(ISO.`9075`.`2`.Value.text("Alice"))"
                )
                #expect(rendering.sql == "SELECT * FROM users WHERE id = $1 AND name = $2")
                #expect(try PostgreSQL.Wire.Value.bound(rendering).count == 2)
            }

            @Test func `bind nulls and blobs`() throws {
                let rendering = try PostgreSQL().render(
                    "UPDATE files SET content = \(ISO.`9075`.`2`.Value.blob([1, 2, 3].map(Byte.init(bitPattern:)))), owner = \(ISO.`9075`.`2`.Value.null)"
                )
                #expect(try PostgreSQL.Wire.Value.bound(rendering).count == 2)
            }

            @Test func `bind a homogeneous array`() throws {
                let rendering = try PostgreSQL().render("SELECT \(ISO.`9075`.`2`.Value.array([.int(1), .int(2)], of: .int))")
                #expect(try PostgreSQL.Wire.Value.bound(rendering).count == 1)
            }

            @Test func `reject a heterogeneous array with a typed error`() throws {
                let rendering = try PostgreSQL().render("SELECT \(ISO.`9075`.`2`.Value.array([.int(1), .text("a")], of: .int))")
                #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try PostgreSQL.Wire.Value.bound(rendering)
                }
            }

            @Test func `reject an invalid value with its failure`() {
                let failure = ISO.`9075`.`2`.Value.Failure("not encodable")
                #expect(throws: ISO.`9075`.`3`.Error.binding(failure)) {
                    try PostgreSQL.Wire.Value.bound(ISO.`9075`.`2`.Rendering(sql: "SELECT $1", values: [.invalid(failure)]))
                }
            }

            @Test func `reject a decimal that is not a number`() throws {
                let rendering = try PostgreSQL().render("SELECT \(ISO.`9075`.`2`.Value.decimal("1,5"))")
                #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try PostgreSQL.Wire.Value.bound(rendering)
                }
            }
        }

        @Suite struct `The start-up` {
            @Test func `reads and writes time in UTC, whatever the server's own time zone`() throws {
                let configuration = try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", database: "postgres")
                #expect(configuration.parameters.contains { $0.name == "TimeZone" && $0.value == "UTC" })
            }

            @Test func `limits each statement a second past the client's own limit`() throws {
                var configuration = try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", database: "postgres")
                configuration.timeout.statement = .seconds(30)
                #expect(configuration.parameters.contains { $0.name == "statement_timeout" && $0.value == "31000" })
            }

            @Test(arguments: [
                (Duration.zero, "1000"), (.seconds(-5), "1000"), (.milliseconds(1_500), "2500"),
                (.milliseconds(Int32.max) - .milliseconds(1_001), "2147483646"),
                (.milliseconds(Int32.max) - .seconds(1), "0"), (.seconds(Int64.max), "0"),
            ])
            func `asks the server for no limit where it can hold none so long`(limit: Duration, written: String) throws {
                var configuration = try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", database: "postgres")
                configuration.timeout.statement = limit
                #expect(configuration.parameters.first { $0.name == "statement_timeout" }?.value == written)
            }

            @Test func `says nothing of an idle transaction unless it is given a limit`() throws {
                let configuration = try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", database: "postgres")
                #expect(!configuration.parameters.contains { $0.name == "idle_in_transaction_session_timeout" })
            }

            @Test(arguments: [
                (Duration.seconds(60), "60000"), (.zero, "1"), (.seconds(-5), "1"), (.milliseconds(1_500), "1500"),
                (.milliseconds(Int32.max - 1), "2147483646"), (.milliseconds(Int32.max), "0"), (.seconds(Int64.max), "0"),
            ])
            func `asks the server to end a transaction that sits idle past its limit`(limit: Duration, written: String) throws {
                var configuration = try PostgreSQL.Configuration(host: PostgreSQL.Configuration.Host("localhost"), user: "postgres", database: "postgres")
                configuration.timeout.idle = limit
                #expect(configuration.parameters.first { $0.name == "idle_in_transaction_session_timeout" }?.value == written)
            }

            @Test(.timeLimit(.minutes(1)), arguments: [Duration.seconds(Int64.max), .seconds(1 << 32), .seconds((1 << 32) + 1)])
            func `waits for a time of any length, and ends with its task`(time: Duration) async {
                let waiting = Task { await PostgreSQL.Database.Engine.pauses(for: time) }
                waiting.cancel()
                #expect(await !waiting.value)
            }

            @Test func `a message fits up to its limit and not one byte over it`() {
                let three = [1, 2, 3].map(Byte.init(bitPattern:))
                let messages: [(PostgreSQL.Wire.Frontend, Int)] = [
                    (.startup(user: "ab", database: "cd"), 16),
                    (.password("abc"), 3),
                    (.query("abc"), 3),
                    (.copyFail("abc"), 3),
                    (.saslInitial(mechanism: "SCRAM-SHA-256", data: three), 3),
                    (.saslInitial(mechanism: "SCRAM-SHA-256", data: nil), 0),
                    (.saslResponse(three), 3),
                    (.gssResponse(three), 3),
                    (.copyData(three), 3),
                    (.parse(statement: "", query: "abc", kinds: []), 3),
                    (.bind(portal: "", statement: "", formats: [], values: [three, nil, three], results: []), 30),
                    (.sync, 0),
                ]
                for (message, size) in messages {
                    #expect(message.fits(in: size), "\(message)")
                    #expect(size == 0 || !message.fits(in: size - 1), "\(message)")
                }
            }

            @Test func `refuses MD5 authentication with an error that names it`() {
                let error = PostgreSQL.Link.failure(.unsupported(.md5(salt: [0, 0, 0, 0].map(Byte.init(bitPattern:)))))
                #expect(error.kind == .authentication)
                #expect(error.message.contains("MD5"))
            }
        }

        @Suite struct `The SCRAM password` {
            static func nonce(of scram: PostgreSQL.Link.Scram) throws -> String {
                let text = String(decoding: scram.initial.map(\.bitPattern), as: UTF8.self)
                return String(text[try #require(text.firstRange(of: ",r=")).upperBound...])
            }

            @Test(.timeLimit(.minutes(1))) func `is prepared with SASLprep`() throws {
                #expect(try PostgreSQL.Link.Scram(user: "app", password: "I\u{AD}X").password.value == "IX")
                #expect(try PostgreSQL.Link.Scram(user: "app", password: "pass 🔑").password.value == "pass 🔑")
            }

            @Test(.timeLimit(.minutes(1))) func `goes with a nonce that no other exchange has`() throws {
                let nonces = try (0..<8).map { _ in try Self.nonce(of: PostgreSQL.Link.Scram(user: "app", password: "p")) }
                #expect(Set(nonces).count == 8)
                #expect(nonces.allSatisfy { $0.utf8.count == 24 })
            }

            @Test(.timeLimit(.minutes(1))) func `is not sent for a challenge that leaves out the client's nonce`() throws {
                var scram = try PostgreSQL.Link.Scram(user: "app", password: "p")
                let error = #expect(throws: PostgreSQL.Error.self) { try scram.answer([Byte](utf8: "r=another,s=QSXCR+Q6sek8bf92,i=4096")) }
                #expect(error?.kind == .authentication)
                #expect(error?.message.hasPrefix("the server's SCRAM challenge: ") == true)
            }

            @Test(.timeLimit(.minutes(1))) func `has to be proven by the server, after its challenge`() throws {
                var scram = try PostgreSQL.Link.Scram(user: "", password: "p")
                #expect(String(decoding: scram.initial.map(\.bitPattern), as: UTF8.self).contains("n=*,"))
                let signature = [Byte](utf8: "v=" + String(repeating: "A", count: 43) + "=")
                let early = #expect(throws: PostgreSQL.Error.self) { try scram.verify(signature) }
                #expect(early?.message == "a SCRAM outcome came before the challenge")
                _ = try scram.answer([Byte](utf8: "r=\(try Self.nonce(of: scram))more,s=QSXCR+Q6sek8bf92,i=4096"))
                let wrong = #expect(throws: PostgreSQL.Error.self) { try scram.verify(signature) }
                #expect(wrong?.kind == .authentication)
                #expect(wrong?.message == "the server did not prove that it knows the password")
                let unread = #expect(throws: PostgreSQL.Error.self) { try scram.verify([Byte](utf8: "?")) }
                #expect(unread?.message.hasPrefix("the server's SCRAM outcome: ") == true)
            }

            @Test(.timeLimit(.minutes(1))) func `that SASLprep prohibits is an authentication error`() {
                #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Link.Scram(user: "app", password: "a\u{7}b") }
            }
        }

        @Suite struct `The wire decoder` {
            @Test func `waits for a whole message, then gives it`() throws {
                var decoder = PostgreSQL.Link.Decoder(phase: .messages)
                let bytes: [Byte] = [0x5A, 0, 0, 0, 5, 0x49].map(Byte.init(bitPattern:))
                let cut: Stream.Decoded<PostgreSQL.Wire.Backend> = try decoder.decode(Array(bytes.prefix(5)).span)
                guard case .more(consumed: let none) = cut else {
                    Issue.record("a cut message gave more than a request for bytes")
                    return
                }
                #expect(none == 0)
                let whole: Stream.Decoded<PostgreSQL.Wire.Backend> = try decoder.decode(bytes.span)
                guard case .message(let message, consumed: let consumed) = whole else {
                    Issue.record("a whole message gave no message")
                    return
                }
                #expect(message == .ready(.idle))
                #expect(consumed == 6)
                #expect(throws: PostgreSQL.Wire.Error.malformed("a message that the end of the connection cut off")) {
                    try decoder.end(Array(bytes.prefix(5)).span)
                }
                #expect(try decoder.end([Byte]().span) == nil)
            }

            @Test func `reads the one byte that answers an SSLRequest`() throws {
                var decoder = PostgreSQL.Link.Decoder(phase: .encryption(.ssl))
                let bytes: [Byte] = [0x53, 0x16].map(Byte.init(bitPattern:))
                let whole: Stream.Decoded<PostgreSQL.Wire.Backend> = try decoder.decode(bytes.span)
                guard case .message(let message, consumed: let consumed) = whole else {
                    Issue.record("the answer gave no message")
                    return
                }
                #expect(message == .ssl(accepted: true))
                #expect(consumed == 1)
            }
        }
    }
#endif
