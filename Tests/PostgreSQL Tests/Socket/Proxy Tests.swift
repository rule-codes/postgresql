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
    import Stream
    import Synchronization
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
            #expect(error?.message == "the proxy's listener has no IPv4 address")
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

    extension `Proxy Tests` {
        static func pause() async throws {
            try await Task.sleep(for: .milliseconds(100))
        }

        static func client(of proxy: PostgreSQL.Proxy, io: IO<Socket.Capabilities>) async throws -> Socket.Connection {
            try await Socket.connect(toFirstOf: [.ipv4(.loopback(port: .init(proxy.configuration.port.value)))], io: io)
        }

        static func link(of proxy: PostgreSQL.Proxy) async throws -> PostgreSQL.Proxy.Link {
            var links = proxy.state.linked.stream.makeAsyncIterator()
            return try #require(await links.next())
        }

        static func rest(of reader: consuming Socket.Reader) async -> [UInt8] {
            var messages = Stream.Messages(reader, PostgreSQL.Proxy.Chunk(), limit: 1_024)
            var received: [UInt8] = []
            do {
                while let chunk = try await messages.next() { received += chunk.map(\.bitPattern) }
            } catch {}
            return received
        }

        static let request = [0, 0, 0, 16, 0x04, 0xD2, 0x16, 0x2E, 0, 0, 0, 1, 0, 0, 0, 2].map(Byte.init(bitPattern:))

        @Test func `a held cancel request arrives, waits for its release, and is processed once its server has closed`() async throws {
            let (slot, port, io) = try await Self.listening()
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1", port: port))
            let hold = proxy.hold()
            let steps = Mutex<[String]>([])
            func step(_ name: String) { steps.withLock { $0.append(name) } }
            async let served: Void = {
                guard let listener = slot.take() else { return }
                let accepted = try await listener.accept()
                let connection = accepted.connection
                let writer = connection.writer
                #expect(await Self.rest(of: connection.reader) == Self.request.map(\.bitPattern))
                step("received")
                try await Self.pause()
                step("closed")
                await writer.close()
            }()
            async let asked: Void = {
                let client = try await Self.client(of: proxy, io: io)
                var writer = client.writer
                try await Self.pause()
                step("sent")
                try await writer.write(Self.request.span)
            }()
            await hold.arrived()
            step("arrived")
            try await Self.pause()
            step("released")
            await hold.release()
            step("processed")
            _ = try await (served, asked)
            #expect(steps.withLock { $0 } == ["sent", "arrived", "released", "received", "closed", "processed"])
            await proxy.close()
        }

        @Test func `a server that still sends to a client that has left is read to its end, not left waiting`() async throws {
            let (slot, port, io) = try await Self.listening()
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1", port: port))
            let hold = proxy.hold()
            let client = try await Self.client(of: proxy, io: io)
            var asking = client.writer
            try await asking.write(Self.request.span)
            await asking.close()
            await client.reader.close()
            guard let listener = slot.take() else { return }
            let accepted = try await listener.accept()
            await hold.arrived()
            var writer = accepted.connection.writer
            let bytes = [Byte](repeating: Byte(bitPattern: 0x20), count: 65_536)
            for _ in 0..<200 { try await writer.write(bytes.span) }
            await writer.close()
            await hold.release()
            await accepted.connection.reader.close()
            await proxy.close()
        }

        @Test func `a request for TLS is not held`() async throws {
            let board = PostgreSQL.Proxy.Board()
            board.lock.withLock { $0.hold = PostgreSQL.Proxy.Hold() }
            #expect(board.taking([0, 0, 0, 8, 0x04, 0xD2, 0x16, 0x2F].map(Byte.init(bitPattern:))) == nil)
            #expect(board.taking([0, 0, 0].map(Byte.init(bitPattern:))) == nil)
            #expect(board.taking(Self.request) != nil)
            #expect(board.taking(Self.request) == nil)
        }

        @Test func `a cut ends both sides of a connection on which nobody speaks`() async throws {
            let (slot, port, io) = try await Self.listening()
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1", port: port))
            async let served = {
                guard let listener = slot.take() else { return [UInt8]() }
                let accepted = try await listener.accept()
                let connection = accepted.connection
                let writer = connection.writer
                let received = await Self.rest(of: connection.reader)
                await writer.close()
                return received
            }()
            let client = try await Self.client(of: proxy, io: io)
            let writer = client.writer
            _ = try await Self.link(of: proxy)
            await proxy.cut()
            #expect(await Self.rest(of: client.reader) == [])
            #expect(try await served == [])
            await writer.close()
            await proxy.close()
        }

        @Test func `a client that leaves ends its link, though its server stays and says nothing`() async throws {
            let (slot, port, io) = try await Self.listening()
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1", port: port))
            let client = try await Self.client(of: proxy, io: io)
            guard let listener = slot.take() else { return }
            let accepted = try await listener.accept()
            let server = accepted.connection
            let link = try await Self.link(of: proxy)
            await client.close()
            for task in link.relaying.withLock(\.tasks) { await task.value }
            let isEnded = link.relaying.withLock(\.isEnded)
            #expect(isEnded)
            await server.close()
            await proxy.close()
        }

        @Test func `an unanswered client hears nothing, and stays connected until the cut`() async throws {
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1"))
            proxy.silence(then: .unanswered)
            let steps = Mutex<[String]>([])
            let client = try await Self.client(of: proxy, io: .platform())
            var writer = client.writer
            let reader = Ownership.Slot(client.reader)
            async let heard: Void = {
                guard let reader = reader.take() else { return }
                let received = await Self.rest(of: reader)
                steps.withLock { $0.append("ended after \(received.count) bytes") }
            }()
            try await writer.write(Self.request.span)
            _ = try await Self.link(of: proxy)
            try await Self.pause()
            steps.withLock { $0.append("cut") }
            await proxy.cut()
            await heard
            #expect(steps.withLock { $0 } == ["cut", "ended after 0 bytes"])
            await writer.close()
            await proxy.close()
        }

        @Test func `a refused client is closed`() async throws {
            let proxy = try await PostgreSQL.Proxy(to: Self.configuration(host: "127.0.0.1"))
            proxy.silence(then: .refused)
            let client = try await Self.client(of: proxy, io: .platform())
            #expect(await Self.rest(of: client.reader) == [])
            await proxy.close()
        }

        @Test func `a link that says it has ended no longer works on its connection`() async throws {
            let (slot, port, io) = try await Self.listening()
            let client = try await Socket.connect(toFirstOf: [.ipv4(.loopback(port: .init(port)))], io: io)
            let server = try await Socket.connect(toFirstOf: [.ipv4(.loopback(port: .init(port)))], io: io)
            guard let listener = slot.take() else { return }
            let accepted = try await listener.accept()
            let link = PostgreSQL.Proxy.Link()
            var board: PostgreSQL.Proxy.Board? = PostgreSQL.Proxy.Board()
            weak let used = board
            if let board { link.relay(accepted.connection, to: server, on: board) }
            board = nil
            #expect(used != nil)
            await link.end()
            #expect(used == nil)
            await client.close()
        }

        @Test func `a link that has ended relays nothing more`() async throws {
            let (slot, port, io) = try await Self.listening()
            let link = PostgreSQL.Proxy.Link()
            await link.end()
            let client = try await Socket.connect(toFirstOf: [.ipv4(.loopback(port: .init(port)))], io: io)
            guard let listener = slot.take() else { return }
            let accepted = try await listener.accept()
            link.relay(accepted.connection, to: nil, on: PostgreSQL.Proxy.Board())
            #expect(await Self.rest(of: client.reader) == [])
        }
    }
#endif
