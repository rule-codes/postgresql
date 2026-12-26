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
}
