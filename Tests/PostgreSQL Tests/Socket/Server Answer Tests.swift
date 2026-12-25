#if Socket && !os(Windows)
    import Byte
    import Cardinal
    import Ownership
    @testable import PostgreSQL
    @testable import PostgreSQL_Proxy
    import PostgreSQL_SQL
    import Socket
    import Socket_Event
    import Stream
    import Testing

    extension `Failure Tests` {
        @Suite(.timeLimit(.minutes(1))) struct `A server that answers as a script says` {
            func connecting(
                _ replies: [[UInt8]],
                tls: PostgreSQL.Configuration.TLS = .disabled
            ) async throws -> PostgreSQL.Error? {
                let io = try IO<Socket.Capabilities>.platform()
                let listener = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                guard case .ipv4(let bound)? = try listener.address else {
                    await listener.close()
                    return nil
                }
                let configuration = PostgreSQL.Configuration(
                    host: try .init("localhost"),
                    port: .init(bound.port.rawValue),
                    user: "u",
                    password: "p",
                    database: "d",
                    tls: tls
                )
                let client = Task { await Self.open(configuration) }
                let accepted = try await listener.accept()
                await Self.answer(with: replies, on: accepted.connection)
                let outcome = await client.value
                await listener.close()
                return outcome
            }

            static func open(_ configuration: PostgreSQL.Configuration) async -> PostgreSQL.Error? {
                let io: IO<Socket.Capabilities>
                do throws(Socket.Failure) {
                    io = try IO<Socket.Capabilities>.platform()
                } catch {
                    return PostgreSQL.Error(kind: .connect, message: "the platform has no IO: \(error)")
                }
                do throws(PostgreSQL.Error) {
                    let link = try await PostgreSQL.Link.open(configuration, io: io)
                    await link.close()
                    return nil
                } catch {
                    return error
                }
            }

            static func answer(with replies: [[UInt8]], on connection: consuming Socket.Connection) async {
                let reading = Ownership.Slot(connection.reader)
                let writing = Ownership.Slot(connection.writer)
                guard let reader = reading.take(), var writer = writing.take() else { return }
                var messages = Stream.Messages(reader, PostgreSQL.Proxy.Chunk(), limit: Cardinal(UInt(1 << 16)))
                for reply in replies {
                    let bytes = reply.map(Byte.init(bitPattern:))
                    do {
                        _ = try await messages.next()
                        try await writer.write(bytes.span)
                    } catch {
                        break
                    }
                }
                await writer.close()
                await messages.surrender().close()
            }

            @Test func `a password asked for in clear text is sent, and the connection is ready`() async throws {
                let password: [UInt8] = [UInt8(ascii: "R"), 0, 0, 0, 8, 0, 0, 0, 3]
                let ready: [UInt8] = [UInt8(ascii: "R"), 0, 0, 0, 8, 0, 0, 0, 0, UInt8(ascii: "Z"), 0, 0, 0, 5, UInt8(ascii: "I")]
                #expect(try await connecting([password, ready]) == nil)
            }

            @Test func `a cancel request that the server answers instead of closing its connection is not certain to be processed`() async throws {
                let io = try IO<Socket.Capabilities>.platform()
                let listener = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                let address = try listener.address
                guard case .ipv4(let bound)? = address else {
                    await listener.close()
                    Issue.record("the listener has no IPv4 address")
                    return
                }
                let configuration = PostgreSQL.Configuration(
                    host: try .init("127.0.0.1"),
                    port: .init(bound.port.rawValue),
                    user: "u",
                    database: "d",
                    tls: .disabled
                )
                let asked = Task {
                    try await PostgreSQL.Link.cancel(configuration, process: 1, key: [1, 2, 3, 4].map(Byte.init(bitPattern:)), io: io)
                }
                let accepted = try await listener.accept()
                await Self.answer(with: [Self.failure], on: accepted.connection)
                let error = await #expect(throws: PostgreSQL.Error.self) { try await asked.value }
                #expect(error?.kind == .server)
                await listener.close()
            }

            static let failure: [UInt8] = message("E", Array("SERROR\0C57014\0Mcanceling statement due to user request\0\0".utf8))

            static func message(_ type: Unicode.Scalar, _ body: [UInt8]) -> [UInt8] {
                [UInt8(ascii: type), 0, 0, 0, UInt8(body.count + 4)] + body
            }

            static func complete(_ tag: String, status: Unicode.Scalar) -> [UInt8] {
                message("1", []) + message("2", []) + message("n", []) + message("C", Array("\(tag)\0".utf8)) + message("Z", [UInt8(ascii: status)])
            }

            @Test func `a rollback that a cancel request stops is sent again, and the body's error comes out`() async throws {
                let io = try IO<Socket.Capabilities>.platform()
                let listener = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                let address = try listener.address
                guard case .ipv4(let bound)? = address else {
                    await listener.close()
                    Issue.record("the listener has no IPv4 address")
                    return
                }
                var configuration = PostgreSQL.Configuration(
                    host: try .init("127.0.0.1"),
                    port: .init(bound.port.rawValue),
                    user: "u",
                    database: "d",
                    tls: .disabled
                )
                configuration.poolSize = 1
                let database = try PostgreSQL.Database(configuration: configuration)
                let writing = Task {
                    try await database.write { (_: borrowing PostgreSQL.Connection) throws(PostgreSQL.Error) in
                        throw PostgreSQL.Error(kind: .value, message: "refused")
                    }
                }
                let accepted = try await listener.accept()
                await Self.answer(
                    with: [
                        Self.message("R", [0, 0, 0, 0]) + Self.message("Z", [UInt8(ascii: "I")]),
                        Self.complete("BEGIN", status: "T"),
                        Self.failure + Self.message("Z", [UInt8(ascii: "E")]),
                        Self.complete("ROLLBACK", status: "I"),
                    ],
                    on: accepted.connection
                )
                let error = await #expect(throws: PostgreSQL.Error.self) { try await writing.value }
                #expect(error?.kind == .value)
                await database.close()
                await listener.close()
            }

            @Test func `a server that accepts TLS and then speaks something else fails the handshake`() async throws {
                let failure = try await connecting([[UInt8(ascii: "S")], [UInt8](repeating: 0x20, count: 64)], tls: .required)
                #expect(failure?.kind == .tls)
                #expect(failure?.message.contains("handshake") == true, "\(String(describing: failure))")
            }
        }
    }
#endif
