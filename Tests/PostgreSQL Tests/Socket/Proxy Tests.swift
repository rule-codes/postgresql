#if Socket && !os(Windows)
    import Byte
    import Foundation
    import ISO_9075_3
    import Ownership
    import PostgreSQL
    @testable import PostgreSQL_Proxy
    import PostgreSQL_SQL
    import PostgreSQL_Scratch
    import PostgreSQL_Test_Support
    import Socket
    import Socket_Event
    import Testing

    @Suite(.timeLimit(.minutes(1))) struct `Proxy Tests` {
        static func configuration(host: String, port: UInt16 = 1) throws -> PostgreSQL.Configuration {
            PostgreSQL.Configuration(host: try .init(host), port: .init(port), user: "u", database: "d", poolSize: 1)
        }

        @Test func `a proxy whose address is taken does not start`() async throws {
            let first = try await PostgreSQL.Proxy(to: Self.configuration(host: "localhost"))
            let port = first.configuration.port.value
            let error = await #expect(throws: PostgreSQL.Error.self) {
                _ = try await PostgreSQL.Proxy(to: Self.configuration(host: "localhost"), on: .ipv4(.loopback(port: .init(port))))
            }
            #expect(error?.message.hasPrefix("the proxy cannot listen: ") == true)
            await first.close()
        }

        @Test func `a proxy that listens on no IPv4 address does not start`() async throws {
            let path = "/tmp/\(PostgreSQL.Scratch.fresh().name)"
            let address = Socket.Address.unix(try Kernel.Socket.Address.Unix(path: .init(path)))
            let error = await #expect(throws: PostgreSQL.Error.self) {
                _ = try await PostgreSQL.Proxy(to: Self.configuration(host: "localhost"), on: address)
            }
            #expect(error?.message.hasPrefix("the proxy's listener has no port: ") == true)
            try FileManager.default.removeItem(atPath: path)
        }

        @Test(arguments: [
            "localhost", "127.0.0.1", "::1", "[v1.x]", "nothing.invalid", String(repeating: "a", count: 64),
            "/nonexistent", "/" + String(repeating: "a", count: 200),
        ])
        func `a client of a server out of reach is closed, not left waiting`(host: String) async throws {
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: host))
            var configuration = proxy.configuration
            configuration.timeout.connect = .seconds(50)
            let database = try PostgreSQL.Database(configuration: configuration)
            let start = ContinuousClock.now
            await #expect(throws: ISO.`9075`.`3`.Error.self) { try await database.execute("SELECT 1") }
            #expect(ContinuousClock.now - start < .seconds(40), "the client waited for its limit of time")
            #expect(proxy.forwarded == 0)
            await database.close()
            await proxy.close()
        }
    }

    extension `Proxy Tests` {
        static func listening() async throws -> (listener: Ownership.Slot<Socket.Listener>, port: UInt16, io: IO<Socket.Capabilities>) {
            let io = try IO<Socket.Capabilities>.platform()
            let listener = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
            guard case .ipv4(let bound)? = try listener.address else { throw PostgreSQL.Error(kind: .connect, message: "no address") }
            return (Ownership.Slot(listener), bound.port.rawValue, io)
        }

        @Test func `a client that leaves while its server still sends ends both halves`() async throws {
            let (slot, port, io) = try await Self.listening()
            let sending = Task {
                guard let listener = slot.take() else { return }
                let accepted = try await listener.accept()
                var writer = accepted.connection.writer
                let bytes = [Byte](repeating: Byte(bitPattern: 0x20), count: 65_536)
                do {
                    while true { try await writer.write(bytes.span) }
                } catch {}
                await writer.close()
                await listener.close()
            }
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1", port: port))
            let client = try await Socket.connect(
                toFirstOf: [.ipv4(.loopback(port: .init(proxy.configuration.port.value)))],
                io: io
            )
            await client.close()
            try await sending.value
            #expect(proxy.forwarded == 1)
            await proxy.close()
        }
    }
#endif
