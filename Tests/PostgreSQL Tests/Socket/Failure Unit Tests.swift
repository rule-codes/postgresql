#if Socket && !os(Windows)
    import ISO_9075_3
    import ISO_9075_2
    import IETF_RFC_3986
    @testable import PostgreSQL
    @testable import PostgreSQL_SQL
    import Byte
    import Foundation
    import PostgreSQL_Wire
    import Socket
    import Socket_Event
    import SQL
    import Testing
    import TLS

    @Suite struct `Failure Tests` {}

    extension `Failure Tests` {
        @Suite struct `A failure of the server or the client` {
            @Test func `an ISO error keeps its kind and its state`() {
                #expect(PostgreSQL.Error(.decoding("d")).kind == .value)
                #expect(PostgreSQL.Error(.connection("c")).kind == .connect)
                #expect(PostgreSQL.Error(.execution("e")).kind == .server)
                #expect(PostgreSQL.Error(.transaction("t")).message == "t")
                let unbound = PostgreSQL.Error(.binding(ISO.`9075`.`2`.Value.Failure("no value")))
                #expect(unbound.kind == .value)
                #expect(unbound.message.contains("no value"))
            }

            @Test func `an error is its server's only while it is the one the last statement gave`() {
                let failures = PostgreSQL.Connection.Failures()
                #expect(failures.original(of: .execution("a")) == nil)
                failures.record(PostgreSQL.Error(kind: .server, message: "first"), as: .execution("a"))
                failures.record(PostgreSQL.Error(kind: .server, message: "second"), as: .execution("b"))
                #expect(failures.original(of: .execution("b"))?.message == "second")
                #expect(failures.original(of: .execution("a")) == nil)
            }

            @Test func `an information_schema type the client does not know has no kind`() {
                let known: [(String, ISO.`9075`.`2`.Value.Kind)] = [
                    ("smallint", .int), ("integer", .int), ("bigint", .int), ("boolean", .bool), ("double precision", .double), ("real", .double),
                    ("text", .text), ("character varying", .text), ("character", .text), ("citext", .text), ("bytea", .blob),
                    ("timestamp with time zone", .timestamp), ("timestamp without time zone", .timestamp), ("uuid", .uuid),
                    ("numeric", .decimal), ("json", .json), ("jsonb", .json),
                ]
                for (type, kind) in known { #expect(ISO.`9075`.`2`.Value.Kind(information: type) == kind, "\(type)") }
                #expect(ISO.`9075`.`2`.Value.Kind(information: "point") == nil)
            }

            @Test func `fields without a code or without a message still say what happened`() {
                #expect(PostgreSQL.Error(fields: []).message == "the server refused")
                let crash = PostgreSQL.Error(fields: [.init(.code, "57P02")])
                #expect(crash.message == "57P02")
                #expect(crash.kind == .closed)
                #expect(crash.code == .shutdown.crash)
                let role = PostgreSQL.Error(fields: [.init(.code, "28000"), .init(.message, "no such role")])
                #expect(role.kind == .authentication)
                #expect(role.code == .invalid.authorization)
                let shutdown = PostgreSQL.Error(fields: [.init(.code, "57P01"), .init(.message, "terminating")])
                #expect(shutdown.code == .shutdown.admin)
                #expect(shutdown.kind == .closed)
            }

            @Test func `a binary value of the wrong length is refused, saying how long it is`() {
                let short = [Byte](utf8: "abc")
                let failure = #expect(throws: ISO.`9075`.`2`.Value.Failure.self) {
                    try PostgreSQL.Wire.Value(kind: .int4, format: .binary, bytes: short).value
                }
                #expect("\(String(describing: failure))".contains("3 bytes"))
            }

            @Test func `a missing password and a refused wire step are named`() {
                let configuration = PostgreSQL.Configuration(host: .network(.registeredName("db")), user: "u", database: "d")
                #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Link.password(configuration) }
                let refused = #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Link.wire { () throws(PostgreSQL.Wire.Query.Failure) in
                        var query = PostgreSQL.Wire.Query()
                        return try query.finish()
                    }
                }
                #expect(refused?.kind == .server)
            }
        }

        @Suite struct `A cancel request` {
            @Test(.timeLimit(.minutes(1))) func `is sent once the server has closed its connection`() async throws {
                let io: IO<Socket.Capabilities> = try IO.platform()
                let server = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                guard case .ipv4(let bound)? = try server.address else {
                    await server.close()
                    Issue.record("the listener has no IPv4 address")
                    return
                }
                let configuration = PostgreSQL.Configuration(
                    host: try .init("127.0.0.1"),
                    port: IETF.RFC.`3986`.URI.Port(bound.port.rawValue),
                    user: "u",
                    database: "d",
                    tls: .init(mode: .disabled)
                )
                let asked = Task {
                    try await PostgreSQL.Link.cancel(configuration, process: 1, key: [1, 2, 3, 4].map(Byte.init(bitPattern:)), io: io)
                    return ContinuousClock.now
                }
                let accepted = try await server.accept()
                try await Task.sleep(for: .milliseconds(100))
                let closing = ContinuousClock.now
                await accepted.connection.close()
                await server.close()
                #expect(try await asked.value >= closing)
            }
        }

        @Suite struct `A connection that a cancelled task asks for` {
            @Test(.timeLimit(.minutes(1))) func `is a cancelled error, not a connect error`() async throws {
                let io: IO<Socket.Capabilities> = try IO.platform()
                let connecting = Task {
                    unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                    _ = try await PostgreSQL.Link.connect([], io: io)
                }
                let error = await #expect(throws: PostgreSQL.Error.self) { try await connecting.value }
                #expect(error?.kind == .cancelled)
            }
        }

        @Suite struct `A cancel request that its server stops reading` {
            @Test(.timeLimit(.minutes(1))) func `is an error`() async throws {
                let io: IO<Socket.Capabilities> = try IO.platform()
                let server = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                guard case .ipv4(let bound)? = try server.address else {
                    await server.close()
                    Issue.record("the listener has no IPv4 address")
                    return
                }
                let configuration = PostgreSQL.Configuration(
                    host: try .init("127.0.0.1"),
                    port: IETF.RFC.`3986`.URI.Port(bound.port.rawValue),
                    user: "u",
                    database: "d",
                    tls: .disabled
                )
                let asked = Task {
                    try await PostgreSQL.Link.cancel(configuration, process: 1, key: [Byte](repeating: Byte(bitPattern: 0), count: 1 << 24), io: io)
                }
                let accepted = try await server.accept()
                await `A server that answers as a script says`.answer(with: [[UInt8]](), on: accepted.connection) {
                    asked.cancel()
                    _ = await asked.result
                    return []
                }
                await server.close()
                let error = await #expect(throws: PostgreSQL.Error.self) { try await asked.value }
                #expect(error?.kind == .closed)
                #expect(error?.message.hasPrefix("the server did not take the cancel request: writing to the server failed: ") == true, "\(String(describing: error))")
            }
        }

        @Suite struct `The server a TLS certificate has to name` {
            func configuration(_ host: String, mode: PostgreSQL.Configuration.TLS.Mode) throws -> PostgreSQL.Configuration {
                PostgreSQL.Configuration(
                    host: try .init(host),
                    user: "u",
                    database: "d",
                    tls: .init(mode: mode)
                )
            }

            @Test func `is the host's name, or its address`() throws {
                let name = try PostgreSQL.Link.reference(configuration("db.example.com", mode: .verified), addresses: [])
                #expect("\(name)".contains("db.example.com"))
                let four = try PostgreSQL.Link.reference(configuration("127.0.0.1", mode: .required), addresses: [])
                let six = try PostgreSQL.Link.reference(configuration("::1", mode: .required), addresses: [])
                #expect("\(four)" != "\(six)")
                #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Link.reference(configuration("/tmp", mode: .required), addresses: [])
                }
            }

            @Test(.timeLimit(.minutes(1))) func `is the address connected to, when the host's name is no domain name`() async throws {
                let addresses = try await PostgreSQL.Link.addresses(configuration("127.0.0.1", mode: .required))
                let reference = try PostgreSQL.Link.reference(configuration("my_host", mode: .required), addresses: addresses)
                #expect("\(reference)".contains("127"), "\(reference)")
            }

            @Test(
                .timeLimit(.minutes(1)),
                arguments: [
                    (String(repeating: "a", count: 64) + ".example", "the host \(String(repeating: "a", count: 64)).example: "),
                    ("no.such.host.invalid", "the host no.such.host.invalid was not found: "),
                    ("/" + String(repeating: "a", count: 200), "the socket path /aaa"),
                ]
            )
            func `that cannot be reached by its name is a connect error that says why`(host: String, start: String) async throws {
                let configuration = try configuration(host, mode: .disabled)
                let error = await #expect(throws: PostgreSQL.Error.self) { try await PostgreSQL.Link.addresses(configuration) }
                #expect(error?.kind == .connect)
                #expect(error?.message.hasPrefix(start) == true, "\(String(describing: error))")
            }

            @Test(.timeLimit(.minutes(1))) func `of an unknown address version is an unsupported mechanism`() async throws {
                let configuration = try configuration("[v1.fe80::a+en1]", mode: .required)
                #expect(configuration.host.description == "[v1.fe80::a+en1]")
                let dialled = await #expect(throws: PostgreSQL.Error.self) {
                    try await PostgreSQL.Link.addresses(configuration)
                }
                #expect(dialled?.message.contains("address mechanism not supported") == true)
                let named = #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Link.reference(configuration, addresses: [])
                }
                #expect(named?.message.contains("address mechanism not supported") == true)
            }

            @Test func `is written as the host was given`() throws {
                #expect(try configuration("db.example.com", mode: .disabled).host.description == "db.example.com")
                #expect(try configuration("127.0.0.1", mode: .disabled).host.description == "127.0.0.1")
                #expect(try configuration("::1", mode: .disabled).host.description == "::1")
                #expect(try configuration("/tmp", mode: .disabled).host.description.hasPrefix("/tmp"))
            }

            @Test func `roots that are no certificate, and a file that is not there, are refused`() throws {
                #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Configuration.TLS.verified(rootCertificates: [.pem("no certificate")]).verification()
                }
                #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Configuration.TLS.verified(rootCertificates: [.file("/no/such/file.pem")]).verification()
                }
                #expect(throws: PostgreSQL.Error.self) {
                    try PostgreSQL.Configuration.TLS.verified(rootCertificates: [.pem("-----BEGIN CERTIFICATE-----\n?\n-----END CERTIFICATE-----")]).verification()
                }
                #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Configuration.TLS.Certificate.file("/etc").pem() }
                #expect(try PostgreSQL.Configuration.TLS.Certificate.file("/etc/hosts").pem().isEmpty == false)
                _ = try PostgreSQL.Configuration.TLS.required.verification()
            }

            static let root = """
                -----BEGIN CERTIFICATE-----
                MIIBbzCCARWgAwIBAgIUNjHXcuwbYTis4YdLcJVgHFe+2L4wCgYIKoZIzj0EAwIw
                DDEKMAgGA1UEAwwBcjAgFw0yNjEyMjcxNTE4MTZaGA8yMTI2MTIwMzE1MTgxNlow
                DDEKMAgGA1UEAwwBcjBZMBMGByqGSM49AgEGCCqGSM49AwEHA0IABNuEQI8QbanD
                FmxZfM31bxBry9e+J0VUpXLw0lKtX+mHjSuLMiEQ5RyoYvTmIoWPvje4701Qkyxv
                g74KCiuTi7SjUzBRMB0GA1UdDgQWBBQQzVdeJGb4rOnHMGz37xfurFbzijAfBgNV
                HSMEGDAWgBQQzVdeJGb4rOnHMGz37xfurFbzijAPBgNVHRMBAf8EBTADAQH/MAoG
                CCqGSM49BAMCA0gAMEUCIEnfa9phUCsNVyI86MYAinz1KBGpd19Pdiw98DF9Okho
                AiEAqMOZRFee+xQfb2oAJjIW5/pj65vR6/5mRyN+PUpk23k=
                -----END CERTIFICATE-----
                """

            static func anchors(_ verification: TLS.Client.Verification) -> Int? {
                guard case .trusted(let trust) = verification else { return nil }
                return trust.anchors.count
            }

            @Test(.timeLimit(.minutes(1))) func `roots are the given ones, all of them, or else the platform's`() throws {
                let two = PostgreSQL.Configuration.TLS.verified(rootCertificates: [.pem(Self.root), .pem(Self.root)])
                #expect(try Self.anchors(two.verification()) == 2)
                #expect(try Self.anchors(PostgreSQL.Configuration.TLS.required.verification()) == nil)
                let platform = try #require(Self.anchors(PostgreSQL.Configuration.TLS.verified.verification()))
                #expect(platform > 0)
                let path = FileManager.default.temporaryDirectory.appendingPathComponent("postgresql-\(UUID()).pem").path
                try Self.root.write(toFile: path, atomically: true, encoding: .utf8)
                defer { try? FileManager.default.removeItem(atPath: path) }
                let verified = PostgreSQL.Configuration.TLS.verified
                #expect(try Self.anchors(verified.verification(store: TLS.Trust.Store(bundles: [path]))) == 1)
                let none = #expect(throws: PostgreSQL.Error.self) { try verified.verification(store: TLS.Trust.Store(bundles: ["/no/such/file.pem"])) }
                #expect(none?.message == "the platform has no file of trusted roots")
                try "-----BEGIN CERTIFICATE-----\n?\n-----END CERTIFICATE-----".write(toFile: path, atomically: true, encoding: .utf8)
                let unread = #expect(throws: PostgreSQL.Error.self) { try verified.verification(store: TLS.Trust.Store(bundles: [path])) }
                #expect(unread?.message.hasPrefix("the platform's trusted roots are unreadable: ") == true)
            }

            @Test(.timeLimit(.minutes(1))) func `is reached at an address of either version without a lookup`() async throws {
                let addresses = try await [
                    PostgreSQL.Link.addresses(configuration("127.0.0.1", mode: .disabled)),
                    PostgreSQL.Link.addresses(configuration("::1", mode: .disabled)),
                ]
                guard case .ipv4(let four)? = addresses[0].first, case .ipv6(let six)? = addresses[1].first else {
                    Issue.record("\(addresses)")
                    return
                }
                #expect(four.port.rawValue == 5432)
                #expect(six.port.rawValue == 5432)
            }

            @Test func `an array element reads as a boolean where its decoder is asked for one`() throws {
                var decoder = PostgreSQL.Array<Int>.Field.Decoder(field: .init(value: .text("t")))
                #expect(try decoder.decode(Bool.self) == true)
            }
        }
    }
#endif
