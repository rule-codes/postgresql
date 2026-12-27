import Binary
import Byte
import Cardinal
import PostgreSQL_Wire
import Testing

@Suite
struct `PostgreSQL.Wire.Reader Tests` {
    @Test(arguments: [Capture.scram, .extended, .error, .notification, .copy, .binary])
    func `every message of a capture writes its bytes again`(capture: Capture) throws {
        let messages = try capture.messages()
        #expect(messages.frontend.serialized == capture.bytes(.frontend))
        #expect(messages.backend.serialized == capture.bytes(.backend))
    }

    @Test
    func `start-up with SCRAM reads the SSLRequest, the start-up and each SASL message`() throws {
        let messages = try Capture.scram.messages()
        let frontend = messages.frontend
        #expect(frontend[0] == .sslRequest)
        #expect(
            frontend[1]
                == .startup(
                    version: .three,
                    parameters: [
                        PostgreSQL.Wire.Parameter(name: "user", value: "wire"),
                        PostgreSQL.Wire.Parameter(name: "database", value: "wire"),
                        PostgreSQL.Wire.Parameter(name: "application_name", value: "wire"),
                    ]
                )
        )
        guard case .saslInitial(let mechanism, let data?) = frontend[2] else {
            Issue.record("SASLInitialResponse expected, got \(frontend[2])")
            return
        }
        #expect(mechanism == "SCRAM-SHA-256")
        #expect(String(decoding: data, as: UTF8.self).hasPrefix("n,,n=,r="))
        guard case .saslResponse(let final) = frontend[3] else {
            Issue.record("SASLResponse expected, got \(frontend[3])")
            return
        }
        #expect(String(decoding: final, as: UTF8.self).hasPrefix("c=biws,r="))
        #expect(frontend[4] == .query("SELECT 1 AS one, 'a'::text AS t"))
        #expect(frontend[5] == .terminate)

        let backend = messages.backend
        #expect(backend[0] == .ssl(accepted: false))
        #expect(backend[1] == .authentication(.sasl(["SCRAM-SHA-256"])))
        #expect(backend.contains(.parameter(PostgreSQL.Wire.Parameter(name: "server_encoding", value: "UTF8"))))
        #expect(backend.contains(.ready(.idle)))
        #expect(
            backend.suffix(4).first
                == .columns([
                    PostgreSQL.Wire.Column(name: "one", kind: .int4, size: 4, format: .text),
                    PostgreSQL.Wire.Column(name: "t", kind: .text, size: -1, format: .text),
                ])
        )
        #expect(backend.suffix(3).first == .row([[Byte](utf8: "1"), [Byte](utf8: "a")]))
        #expect(backend.suffix(2).first == .commandComplete("SELECT 1"))
    }

    @Test
    func `an extended query reads Parse, Bind with its values, Describe, Execute and Sync`() throws {
        let messages = try Capture.extended.messages()
        let query = Array(messages.frontend.dropFirst(4).prefix(5))
        #expect(
            query == [
                .parse(statement: "", query: "SELECT $1::int8 + $2::int8 AS sum, $3::text AS t ", kinds: []),
                .bind(
                    portal: "",
                    statement: "",
                    formats: [],
                    values: [[Byte](utf8: "40"), [Byte](utf8: "2"), [Byte](utf8: "x")],
                    results: [.text]
                ),
                .describe(.portal("")),
                .execute(portal: "", limit: 0),
                .sync,
            ]
        )
        #expect(
            Array(messages.backend.suffix(6))
                == [
                    .parseComplete,
                    .bindComplete,
                    .columns([
                        PostgreSQL.Wire.Column(name: "sum", kind: .int8, size: 8, format: .text),
                        PostgreSQL.Wire.Column(name: "t", kind: .text, size: -1, format: .text),
                    ]),
                    .row([[Byte](utf8: "42"), [Byte](utf8: "x")]),
                    .commandComplete("SELECT 1"),
                    .ready(.idle),
                ]
        )
    }

    @Test
    func `an error reads its fields`() throws {
        let backend = try Capture.error.messages().backend
        guard case .error(let fields) = backend.suffix(2).first else {
            Issue.record("ErrorResponse expected, got \(String(describing: backend.suffix(2).first))")
            return
        }
        #expect(fields[.level] == "ERROR")
        #expect(fields[.code] == "22012")
        #expect(fields[.message] == "division by zero")
        #expect(backend.last == .ready(.idle))
    }

    @Test
    func `a notification reads its channel and payload`() throws {
        let backend = try Capture.notification.messages().backend
        let notifications = backend.compactMap { message -> String? in
            if case .notification(_, let channel, let payload) = message { channel + ":" + payload } else { nil }
        }
        #expect(notifications == ["c:hello"])
    }

    @Test
    func `COPY reads both directions of CopyData`() throws {
        let messages = try Capture.copy.messages()
        let sent = messages.frontend.flatMap { message -> [Byte] in if case .copyData(let data) = message { data } else { [] } }
        #expect(sent == [Byte](utf8: "1\n2\n\\.\n"))
        #expect(messages.frontend.contains(.copyDone))
        #expect(messages.backend.contains(.copyIn(format: .text, columns: [.text])))
        #expect(messages.backend.contains(.copyOut(format: .text, columns: [.text])))
        #expect(messages.backend.contains(.copyData([Byte](utf8: "1\n"))))
        #expect(messages.backend.contains(.copyData([Byte](utf8: "2\n"))))
        #expect(messages.backend.contains(.commandComplete("COPY 2")))
    }

    @Test
    func `a message comes whole only once all its bytes are there`() throws {
        let bytes = [Byte](PostgreSQL.Wire.Backend.commandComplete("SELECT 1"))
        var reader = PostgreSQL.Wire.Reader(limit: 64, phase: .messages)
        reader.append(bytes.prefix(7))
        #expect(try reader.backend() == nil)
        reader.append(bytes.dropFirst(7))
        #expect(try reader.backend() == .commandComplete("SELECT 1"))
        #expect(try reader.backend() == nil)
    }

    @Test
    func `a length over the limit is refused`() {
        var reader = PostgreSQL.Wire.Reader(limit: 16, phase: .messages)
        reader.append([Byte](PostgreSQL.Wire.Backend.commandComplete("a tag longer than sixteen bytes")))
        #expect(throws: PostgreSQL.Wire.Error.length(36)) { try reader.backend() }
    }

    @Test
    func `the size of a message is told once its header is whole, and a negative length is refused`() throws {
        let reader = PostgreSQL.Wire.Reader(limit: 64, phase: .messages)
        let bytes = [Byte](PostgreSQL.Wire.Backend.commandComplete("SELECT 1"))
        #expect(try reader.size(of: Array(bytes.prefix(4)).span) == nil)
        #expect(try reader.size(of: Array(bytes.prefix(5)).span) == Cardinal(UInt(bytes.count)))
        let negative: [Byte] = [0x5A, 0xFF, 0xFF, 0xFF, 0xFF].map(Byte.init(bitPattern:))
        #expect(throws: PostgreSQL.Wire.Error.length(-1)) { try reader.size(of: negative.span) }
    }

    @Test
    func `the answer to SSLRequest is one byte, and the byte after it stays buffered`() throws {
        var reader = PostgreSQL.Wire.Reader(limit: 64)
        reader.observe(PostgreSQL.Wire.Frontend.sslRequest)
        reader.append([Byte(bitPattern: 0x53), Byte(bitPattern: 0x00)])
        #expect(try reader.backend() == .ssl(accepted: true))
        #expect(reader.buffered == 1)
    }

    @Test
    func `a message p outside authentication is refused`() {
        var reader = PostgreSQL.Wire.Reader(limit: 64, phase: .messages)
        reader.append([Byte](PostgreSQL.Wire.Frontend.password("secret")))
        #expect(throws: PostgreSQL.Wire.Error.self) { try reader.frontend() }
    }

    @Test(arguments: [
        PostgreSQL.Wire.Frontend.cancel(process: 42, key: [Byte](repeating: Byte(bitPattern: 7), count: 32)),
        .gssEncryptionRequest,
        .close(.statement("s")),
        .flush,
        .copyFail("stop"),
        .functionCall(function: 1598, formats: [.binary], arguments: [nil, [Byte(bitPattern: 1)]], result: .binary),
        .parse(statement: "s", query: "SELECT $1", kinds: [.int8]),
    ])
    func `a frontend message reads back as itself`(message: PostgreSQL.Wire.Frontend) throws {
        var reader = PostgreSQL.Wire.Reader(limit: 1024, phase: .messages)
        if case .cancel = message { reader.phase = .startup }
        if case .gssEncryptionRequest = message { reader.phase = .startup }
        reader.append([Byte](message))
        #expect(try reader.frontend() == message)
    }

    @Test(arguments: [
        PostgreSQL.Wire.Backend.negotiate(version: .three, unrecognized: ["_pq_.option"]),
        .key(process: 7, key: [Byte](repeating: Byte(bitPattern: 9), count: 256)),
        .authentication(.md5(salt: [Byte](utf8: "salt"))),
        .authentication(.cleartext),
        .notice([PostgreSQL.Wire.Field.Value(.severity, "NOTICE"), PostgreSQL.Wire.Field.Value(.message, "m")]),
        .parameters([.int8, .text]),
        .portalSuspended,
        .noData,
        .emptyQuery,
        .closeComplete,
        .functionResult(nil),
        .copyBoth(format: .binary, columns: [.binary]),
        .ready(.failed),
    ])
    func `a backend message reads back as itself`(message: PostgreSQL.Wire.Backend) throws {
        var reader = PostgreSQL.Wire.Reader(limit: 1024, phase: .messages)
        reader.append([Byte](message))
        #expect(try reader.backend() == message)
    }

    @Test
    func `a BackendKeyData key longer than 256 bytes is refused`() {
        var reader = PostgreSQL.Wire.Reader(limit: 1024, phase: .messages)
        reader.append([Byte](PostgreSQL.Wire.Backend.key(process: 7, key: [Byte](repeating: Byte(bitPattern: 9), count: 257))))
        #expect(throws: PostgreSQL.Wire.Error.self) { try reader.backend() }
    }

    static func backend(
        _ hex: String,
        phase: PostgreSQL.Wire.Reader.Phase = .messages
    ) throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Backend? {
        var reader = PostgreSQL.Wire.Reader(limit: 1024, phase: phase)
        reader.append(Capture.bytes(hex: hex))
        return try reader.backend()
    }

    static func frontend(
        _ hex: String,
        phase: PostgreSQL.Wire.Reader.Phase = .messages
    ) throws(PostgreSQL.Wire.Error) -> PostgreSQL.Wire.Frontend? {
        var reader = PostgreSQL.Wire.Reader(limit: 1024, phase: phase)
        reader.append(Capture.bytes(hex: hex))
        return try reader.frontend()
    }

    @Test(arguments: [
        ("5a00000004", "a byte past the end of the message"),
        ("5a0000000558", "the transaction status 88"),
        ("5a000000064900", "1 bytes after the end of the message"),
        ("740000000500", "an integer of 2 bytes past the end of the message"),
        ("44000000080001fffe", "an integer of 4 bytes past the end of the message"),
        ("440000000a0001fffffffe", "a value of length -2"),
        ("440000000b000100000002aa", "2 bytes past the end of the message"),
        ("43000000064f4b", "a string with no zero byte"),
        ("470000000702ffff", "the copy format 2"),
        ("4700000009000001ffff", "the format -1"),
        ("520000000800000063", "the authentication request 99"),
        ("4b0000000b00000001aabbcc", "a BackendKeyData key of 3 bytes"),
    ])
    func `a malformed message of the backend is refused, and says what is wrong`(hex: String, reason: String) {
        #expect(throws: PostgreSQL.Wire.Error.malformed(reason)) { try Self.backend(hex) }
    }

    @Test
    func `a malformed message of the frontend is refused, and says what is wrong`() {
        #expect(throws: PostgreSQL.Wire.Error.malformed("a cancel key of 3 bytes")) {
            try Self.frontend("0000000f04d2162e00000001aabbcc", phase: .startup)
        }
        #expect(throws: PostgreSQL.Wire.Error.malformed("the object 88 to describe or close")) { try Self.frontend("44000000065800") }
    }

    @Test
    func `a message of an unknown type is refused`() {
        #expect(throws: PostgreSQL.Wire.Error.type(0x01)) { try Self.backend("0100000004") }
        #expect(throws: PostgreSQL.Wire.Error.type(0x01)) { try Self.frontend("0100000004") }
    }

    @Test
    func `a count is unsigned, so a message holds more than 32767 values`() throws {
        let message = PostgreSQL.Wire.Frontend.bind(
            portal: "",
            statement: "",
            formats: [],
            values: [[Byte]?](repeating: nil, count: 40_000),
            results: []
        )
        var reader = PostgreSQL.Wire.Reader(limit: 1_048_576, phase: .messages)
        reader.append([Byte](message))
        #expect(try reader.frontend() == message)
    }

    @Test
    func `a limit no length reaches lets every message through`() throws {
        var reader = PostgreSQL.Wire.Reader(limit: Cardinal(UInt.max), phase: .messages)
        reader.append([Byte](PostgreSQL.Wire.Backend.commandComplete("SELECT 1")))
        #expect(try reader.backend() == .commandComplete("SELECT 1"))
    }

    @Test
    func `a message as long as the limit is read, and one byte longer is refused`() throws {
        let message = PostgreSQL.Wire.Backend.commandComplete("SELECT 1")
        var exact = PostgreSQL.Wire.Reader(limit: 13, phase: .messages)
        exact.append([Byte](message))
        #expect(try exact.backend() == message)
        var short = PostgreSQL.Wire.Reader(limit: 12, phase: .messages)
        short.append([Byte](message))
        #expect(throws: PostgreSQL.Wire.Error.length(13)) { try short.backend() }
    }

    @Test
    func `a message without a body has the least length there is`() throws {
        #expect(try Self.backend("4900000004") == .emptyQuery)
        #expect(throws: PostgreSQL.Wire.Error.length(3)) { try Self.backend("4900000003") }
    }

    @Test
    func `an error of the protocol says what is wrong`() {
        #expect(PostgreSQL.Wire.Error.length(-1).description == "a length of -1")
        #expect(PostgreSQL.Wire.Error.type(1).description == "the type 1")
        #expect(PostgreSQL.Wire.Error.malformed("a").description == "a")
        #expect(PostgreSQL.Wire.Error.unexpected("b").description == "b")
    }

    @Test(arguments: [
        (PostgreSQL.Wire.Encryption.ssl, "53", PostgreSQL.Wire.Backend.ssl(accepted: true)),
        (.ssl, "4e", .ssl(accepted: false)),
        (.gss, "47", .gss(accepted: true)),
        (.gss, "4e", .gss(accepted: false)),
    ])
    func `an answer to an encryption request is one byte both ways`(
        encryption: PostgreSQL.Wire.Encryption,
        hex: String,
        message: PostgreSQL.Wire.Backend
    ) throws {
        #expect(try Self.backend(hex, phase: .encryption(encryption)) == message)
        #expect([Byte](message) == Capture.bytes(hex: hex))
    }

    @Test
    func `an encryption request waits for its byte, takes an error, and refuses any other byte`() throws {
        #expect(try Self.backend("", phase: .encryption(.ssl)) == nil)
        #expect(try Self.backend("450000000500", phase: .encryption(.ssl)) == .error([]))
        #expect(throws: PostgreSQL.Wire.Error.type(0x47)) { try Self.backend("47", phase: .encryption(.ssl)) }
    }

    @Test
    func `the size of an answer to an encryption request is one byte, unless it is an error`() throws {
        let reader = PostgreSQL.Wire.Reader(limit: 64, phase: .encryption(.ssl))
        #expect(try reader.size(of: Capture.bytes(hex: "53").span) == .one)
        #expect(try reader.size(of: [Byte]().span) == nil)
        #expect(try reader.size(of: Capture.bytes(hex: "450000000500").span) == 6)
        let messages = PostgreSQL.Wire.Reader(limit: 64, phase: .messages)
        #expect(try messages.size(of: Capture.bytes(hex: "5300").span) == nil)
    }

    @Test(arguments: [
        (PostgreSQL.Wire.Backend.Authentication.cleartext, PostgreSQL.Wire.Frontend.password("p")),
        (.md5(salt: [Byte](utf8: "salt")), .password("p")),
        (.sasl(["S"]), .saslInitial(mechanism: "S", data: nil)),
        (.saslContinue([]), .saslResponse([Byte](utf8: "r"))),
        (.gss, .gssResponse([Byte](utf8: "g"))),
        (.gssContinue([]), .gssResponse([Byte](utf8: "g"))),
        (.sspi, .gssResponse([Byte](utf8: "g"))),
    ])
    func `a message p is read by the authentication it answers`(
        authentication: PostgreSQL.Wire.Backend.Authentication,
        answer: PostgreSQL.Wire.Frontend
    ) throws {
        var backend = PostgreSQL.Wire.Reader(limit: 64, phase: .messages)
        backend.append([Byte](PostgreSQL.Wire.Backend.authentication(authentication)))
        #expect(try backend.backend() == .authentication(authentication))
        var frontend = PostgreSQL.Wire.Reader(limit: 64, phase: .authentication(authentication))
        frontend.append([Byte](answer))
        #expect(try frontend.frontend() == answer)
    }

    @Test
    func `a message p after AuthenticationOk is refused`() {
        #expect(throws: PostgreSQL.Wire.Error.unexpected("a message p after AuthenticationOk")) {
            try Self.frontend("70000000067000", phase: .authentication(.ok))
        }
    }

    @Test
    func `each transaction status and each format has its code`() {
        #expect(PostgreSQL.Wire.Transaction.block.status == 0x54)
        #expect(PostgreSQL.Wire.Transaction(status: 0x54) == .block)
        #expect(PostgreSQL.Wire.Transaction(status: 0x00) == nil)
        #expect(PostgreSQL.Wire.Format(code: 0) == .text)
        #expect(PostgreSQL.Wire.Format(code: 2) == nil)
    }

    @Test(arguments: [
        ("0000000904d2162f00", PostgreSQL.Wire.Reader.Phase.startup),
        ("0000000904d2163000", .startup),
        ("0000000a000300000000", .startup),
        ("530000000500", .messages),
    ])
    func `a byte after the end of a frontend message is refused`(hex: String, phase: PostgreSQL.Wire.Reader.Phase) {
        #expect(throws: PostgreSQL.Wire.Error.malformed("1 bytes after the end of the message")) { try Self.frontend(hex, phase: phase) }
    }

    @Test
    func `a reader of the frontend follows what it reads`() throws {
        var reader = PostgreSQL.Wire.Reader(limit: 64)
        reader.append([Byte](PostgreSQL.Wire.Frontend.gssEncryptionRequest))
        #expect(try reader.frontend() == .gssEncryptionRequest)
        #expect(reader.phase == .encryption(.gss))
    }

    @Test
    func `a reader of the backend follows what it reads`() throws {
        var reader = PostgreSQL.Wire.Reader(limit: 64, phase: .encryption(.ssl))
        reader.append(Capture.bytes(hex: "4e"))
        #expect(try reader.backend() == .ssl(accepted: false))
        #expect(reader.phase == .startup)
        reader.append([Byte](PostgreSQL.Wire.Backend.authentication(.cleartext)))
        #expect(try reader.backend() == .authentication(.cleartext))
        #expect(reader.phase == .authentication(.cleartext))
    }
}
