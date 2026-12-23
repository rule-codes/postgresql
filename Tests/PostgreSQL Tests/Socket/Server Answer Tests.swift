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

            @Test func `a server that accepts TLS and then speaks something else fails the handshake`() async throws {
                let failure = try await connecting([[UInt8(ascii: "S")], [UInt8](repeating: 0x20, count: 64)], tls: .required)
                #expect(failure?.kind == .tls)
                #expect(failure?.message.contains("handshake") == true, "\(String(describing: failure))")
            }
        }
    }
#endif
