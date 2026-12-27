#if Socket && !os(Windows)
    import Byte
    import Cardinal
    import ISO_9075_2
    import ISO_9075_3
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

            static func answer(
                with replies: [[UInt8]],
                on connection: consuming Socket.Connection,
                stalled: (() async -> [[UInt8]])? = nil
            ) async {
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
                if let stalled {
                    do {
                        _ = try await messages.next()
                        for reply in await stalled() {
                            let bytes = reply.map(Byte.init(bitPattern:))
                            try await writer.write(bytes.span)
                            _ = try await messages.next()
                        }
                        while try await messages.next() != nil {}
                    } catch {}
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

    extension `Failure Tests`.`A server that answers as a script says` {
        struct Refusal: Swift.Error, Equatable {}

        struct Server: ~Copyable {
            let listener: Socket.Listener
            var configuration: PostgreSQL.Configuration

            init() async throws {
                let listener = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: IO<Socket.Capabilities>.platform())
                guard case .ipv4(let bound)? = try listener.address else { throw Refusal() }
                var configuration = PostgreSQL.Configuration(
                    host: try .init("127.0.0.1"),
                    port: .init(bound.port.rawValue),
                    user: "u",
                    database: "d",
                    tls: .disabled
                )
                configuration.poolSize = 1
                self.listener = listener
                self.configuration = configuration
            }

            consuming func close() async { await listener.close() }
        }

        static let opened = Self.message("R", [0, 0, 0, 0]) + Self.message("Z", [UInt8(ascii: "I")])
        static let began = Self.complete("BEGIN", status: "T")
        static let refused = Self.failure + Self.message("Z", [UInt8(ascii: "E")])
        static let rolledBack = Self.complete("ROLLBACK", status: "I")

        static func result<Value: Sendable>(
            of work: @escaping @Sendable (PostgreSQL.Database) async throws -> Value,
            answering replies: [[UInt8]]
        ) async throws -> Result<Value, any Swift.Error> {
            let server = try await Server()
            let database = try PostgreSQL.Database(configuration: server.configuration)
            let client = Task { try await work(database) }
            let accepted = try await server.listener.accept()
            await Self.answer(with: [opened] + replies, on: accepted.connection)
            let result = await client.result
            await database.close()
            await server.close()
            return result
        }

        enum Form: CaseIterable {
            case write, isolation, transaction, isolationOfAnyError, transactionOfAnyError, rollback

            func run(on database: PostgreSQL.Database, throwing isThrowing: Bool = false) async throws {
                func refuse() throws(Refusal) { if isThrowing { throw Refusal() } }
                func fail() throws(ISO.`9075`.`3`.Error) { if isThrowing { throw .execution("mine") } }
                switch self {
                case .write: try await database.write { _ throws(Refusal) in try refuse() }
                case .isolation: try await database.write(isolation: .serializable) { _ throws(ISO.`9075`.`3`.Error) in try fail() }
                case .transaction: try await database.write(transaction: .opened) { _ throws(ISO.`9075`.`3`.Error) in try fail() }
                case .isolationOfAnyError: try await database.write(isolation: .serializable) { _ throws(Refusal) in try refuse() }
                case .transactionOfAnyError: try await database.write(transaction: .opened) { _ throws(Refusal) in try refuse() }
                case .rollback: try await database.withRollback { _ throws(Refusal) in try refuse() }
                }
            }
        }

        @Test(arguments: Form.allCases)
        func `an end that the server refuses is rolled back, and its error comes out of each form of a write`(form: Form) async throws {
            let result = try await Self.result(
                of: { database in try await form.run(on: database) },
                answering: [Self.began, Self.refused, Self.rolledBack]
            )
            let error = #expect(throws: (any Swift.Error).self) { try result.get() }
            #expect("\(String(describing: error))".contains("canceling statement"), "\(String(describing: error))")
        }

        @Test func `a rollback that the server refuses closes the connection, and says so after the body's error`() async throws {
            let refusal = Self.message("E", Array("SERROR\0CXX000\0Mno\0\0".utf8)) + Self.message("Z", [UInt8(ascii: "E")])
            let result = try await Self.result(
                of: { database in
                    try await database.write { _ throws(PostgreSQL.Error) in throw PostgreSQL.Error(kind: .value, message: "mine") }
                },
                answering: [Self.began, refusal]
            )
            let error = #expect(throws: PostgreSQL.Error.self) { try result.get() }
            let text = try #require(error?.message)
            #expect(error?.kind == .closed)
            #expect(text.contains("mine; ROLLBACK failed ("), "\(text)")
            #expect(text.hasSuffix(" and the connection was closed"), "\(text)")
        }

        @Test func `a verified server needs a name, not an address`() throws {
            let configuration = PostgreSQL.Configuration(host: try .init("127.0.0.1"), user: "u", database: "d", tls: .verified)
            #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Database(configuration: configuration) }
        }

        @Test func `the largest pool a server can take opens`() async throws {
            var server = try await Server()
            server.configuration.poolSize = 262_143
            let database = try PostgreSQL.Database(configuration: server.configuration)
            await database.close()
            await server.close()
        }

        @Test(arguments: Form.allCases)
        func `an error of the body comes out of each form of a write as it was thrown`(form: Form) async throws {
            let result = try await Self.result(
                of: { database in try await form.run(on: database, throwing: true) },
                answering: [Self.began, Self.rolledBack]
            )
            let error = #expect(throws: (any Swift.Error).self) { try result.get() }
            switch form {
            case .isolation, .transaction: #expect(error as? ISO.`9075`.`3`.Error == .execution("mine"))
            default: #expect(error as? ISO.`9075`.`3`.Failure<Refusal> == .body(Refusal()))
            }
        }

        @Test func `a count of rows below zero is no count`() async throws {
            let result = try await Self.result(
                of: { database in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in try connection.execute("UPDATE a SET b = 1") }
                },
                answering: [Self.began, Self.complete("UPDATE -1", status: "T"), Self.complete("COMMIT", status: "I")]
            )
            #expect(try result.get() == .zero)
        }

        @Test func `a statement larger than a message may be is refused before it is sent, and its connection stays`() async throws {
            let part = ISO.`9075`.`2`.Value.blob([Byte](repeating: Byte(bitPattern: 0), count: 1 << 20))
            let result = try await Self.result(
                of: { database in
                    var error: PostgreSQL.Error?
                    do throws(PostgreSQL.Error) {
                        try await database.write { connection throws(PostgreSQL.Error) in
                            do throws(ISO.`9075`.`3`.Error) {
                                _ = try connection.execute("SELECT \([ISO.`9075`.`2`.Fragment](repeating: "\(part)", count: 1_024).joined(separator: ", "))")
                            } catch {
                                throw connection.failure(of: error)
                            }
                        }
                    } catch let thrown {
                        error = thrown
                    }
                    return (error, try await Self.isIdle(database))
                },
                answering: [Self.began, Self.rolledBack]
            )
            let (error, isIdle) = try result.get()
            #expect(error?.kind == .value)
            #expect(error?.message == "a message to the server holds at most 1073741824 bytes")
            #expect(error?.statement?.hasPrefix("SELECT $1, $2") == true)
            #expect(isIdle)
        }

        @Test func `a savepoint that does not roll back names itself, the error before it and the refusal`() async throws {
            let result = try await Self.result(
                of: { database in
                    try await database.write { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.savepoint("a") { _ throws(ISO.`9075`.`3`.Error) in throw .execution("before") }
                    }
                },
                answering: [Self.began, Self.complete("SAVEPOINT", status: "T"), Self.refused, Self.rolledBack]
            )
            let error = #expect(throws: (any Swift.Error).self) { try result.get() }
            let text = String(describing: error)
            #expect(text.contains("before"), "\(text)")
            #expect(text.contains("rolling back to savepoint a failed"), "\(text)")
            #expect(text.contains("canceling statement"), "\(text)")
        }

        @Test func `a catalogue whose columns are no text is refused`() async throws {
            let column = Self.message("T", [0, 1, UInt8(ascii: "a"), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 23, 0, 4, 255, 255, 255, 255, 0, 1])
            let row = Self.message("D", [0, 1, 0, 0, 0, 4, 0, 0, 0, 7])
            let answer =
                Self.message("1", []) + Self.message("2", []) + column + row + Self.message("C", Array("SELECT 1\0".utf8))
                + Self.message("Z", [UInt8(ascii: "T")])
            let result = try await Self.result(of: { try await $0.schema() }, answering: [Self.began, answer, Self.rolledBack])
            #expect(throws: ISO.`9075`.`3`.Error.decoding("an information_schema.columns row")) { try result.get() }
        }

        @Test func `a cancelled statement that the server neither ends nor answers is given up with its connection`() async throws {
            var server = try await Server()
            server.configuration.timeout.cancel = .milliseconds(50)
            let database = try PostgreSQL.Database(configuration: server.configuration)
            let client = Task {
                try await database.write { connection throws(PostgreSQL.Error) in
                    do throws(ISO.`9075`.`3`.Error) {
                        _ = try connection.execute("SELECT 1")
                    } catch {
                        throw connection.failure(of: error)
                    }
                }
            }
            let accepted = try await server.listener.accept()
            await Self.answer(with: [Self.opened, Self.began], on: accepted.connection) {
                client.cancel()
                return []
            }
            let error = await #expect(throws: PostgreSQL.Error.self) { try await client.value }
            #expect(error?.kind == .closed)
            await database.close()
            await server.close()
        }

        static func isIdle(_ database: PostgreSQL.Database) async throws -> Bool {
            var next = try await database.engine.lease()
            let isIdle = next.idle
            await next.release()
            return isIdle
        }

        @Test func `a cancelled statement that the server ends keeps its connection`() async throws {
            var server = try await Server()
            server.configuration.timeout.cancel = .seconds(30)
            let database = try PostgreSQL.Database(configuration: server.configuration)
            let client = Task {
                var error: PostgreSQL.Error?
                do throws(PostgreSQL.Error) {
                    try await database.write { connection throws(PostgreSQL.Error) in
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("SELECT 1")
                        } catch {
                            throw connection.failure(of: error)
                        }
                    }
                } catch let thrown {
                    error = thrown
                }
                let checking = Task { try await Self.isIdle(database) }
                let isIdle = await checking.result
                await database.close()
                return (error, try isIdle.get())
            }
            let accepted = try await server.listener.accept()
            await Self.answer(with: [Self.opened, Self.began], on: accepted.connection) {
                client.cancel()
                do {
                    let request = try await server.listener.accept()
                    await request.connection.close()
                    try await Task.sleep(for: .milliseconds(100))
                } catch {}
                return [Self.refused, Self.rolledBack]
            }
            let (error, isIdle) = try await client.value
            #expect(error?.code == .queryCanceled)
            #expect(isIdle)
        }

        @Test func `a server that takes the connection and says nothing is given up after the time to connect`() async throws {
            var server = try await Server()
            server.configuration.timeout.connect = .milliseconds(50)
            let database = try PostgreSQL.Database(configuration: server.configuration)
            let error = await #expect(throws: PostgreSQL.Error.self) { try await database.read { _ throws(PostgreSQL.Error) in } }
            #expect(error?.kind == .timeout)
            #expect(error?.message == "connecting took longer than \(Duration.milliseconds(50))")
            await database.close()
            await server.close()
        }

        @Test(arguments: [0, 262_144] as [Cardinal])
        func `a pool of no connections, or of more than a server can take, is refused`(size: Cardinal) async throws {
            var server = try await Server()
            server.configuration.poolSize = size
            let configuration = server.configuration
            let error = #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Database(configuration: configuration) }
            #expect(error?.message == "a pool holds 1 to 262143 connections, not \(size)")
            await server.close()
        }

        @Test func `roots that hold no certificate are refused before any connection is made`() throws {
            let configuration = PostgreSQL.Configuration(
                host: try .init("db.example.com"),
                user: "u",
                database: "d",
                tls: .verified(rootCertificates: [.pem("no certificate")])
            )
            let error = #expect(throws: PostgreSQL.Error.self) { try PostgreSQL.Database(configuration: configuration) }
            #expect(error?.kind == .tls)
        }
    }
#endif
