#if Socket && !os(Windows)
    internal import Byte
    internal import Domain_Name_System
    internal import Domain_Name_System_ISO_9945
    internal import File_System
    internal import IETF_RFC_1035
    internal import IETF_RFC_1123
    internal import IETF_RFC_3986
    internal import IETF_RFC_4291
    internal import IETF_RFC_791
    internal import IETF_RFC_7677
    internal import IETF_RFC_9525
    internal import IP_Address
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import Socket
    internal import Socket_IP_Address
    internal import Stream
    internal import TLS

    extension PostgreSQL.Link {
        static func open(
            _ configuration: PostgreSQL.Configuration,
            io: IO<Socket.Capabilities>
        ) async throws(PostgreSQL.Error) -> PostgreSQL.Link {
            let addresses = try await Self.addresses(configuration)
            let connection = try await Self.connect(addresses, io: io)
            var link: PostgreSQL.Link =
                if configuration.socket != nil || configuration.tls.mode == .disabled {
                    PostgreSQL.Link(reader: .left(connection.reader), writer: .left(connection.writer))
                } else {
                    try await Self.secure(configuration, connection, addresses: addresses)
                }
            do throws(PostgreSQL.Error) {
                try await link.start(configuration)
            } catch {
                await link.close()
                throw error
            }
            return link
        }

        static func cancel(
            _ configuration: PostgreSQL.Configuration,
            process: Int32,
            key: [Byte],
            io: IO<Socket.Capabilities>
        ) async throws(PostgreSQL.Error) {
            let connection = try await Self.connect(try await Self.addresses(configuration), io: io)
            var writer = connection.writer
            var answers = Stream.Messages(connection.reader, Decoder(phase: .messages), limit: 65_536, piece: 1)
            var failure: PostgreSQL.Error?
            do throws(PostgreSQL.Error) {
                if let answer = try await Self.ask(.cancel(process: process, key: key), of: &answers, through: &writer) {
                    failure = PostgreSQL.Error(kind: .server, message: "the server answered the cancel request with \(answer)")
                }
            } catch {
                failure = PostgreSQL.Error(kind: .closed, message: "the server did not take the cancel request: \(error.message)")
            }
            await writer.close()
            await answers.surrender().close()
            if let failure { throw failure }
        }

        private static func ask(
            _ question: PostgreSQL.Wire.Frontend,
            of answers: inout Stream.Messages<Socket.Reader, Decoder>,
            through writer: inout Socket.Writer
        ) async throws(PostgreSQL.Error) -> PostgreSQL.Wire.Backend? {
            var bytes: [Byte] = []
            PostgreSQL.Wire.Frontend.serialize(question, into: &bytes)
            do throws(Socket.Failure) {
                try await writer.write(bytes.span)
            } catch {
                throw PostgreSQL.Error(kind: .closed, message: "writing to the server failed: \(error)")
            }
            do throws(Stream.Messages<Socket.Reader, Decoder>.Failure) {
                return try await answers.next()
            } catch {
                throw PostgreSQL.Error(kind: .closed, message: "reading from the server failed: \(error)")
            }
        }
    }

    extension PostgreSQL.Link {
        static func addresses(_ configuration: PostgreSQL.Configuration) async throws(PostgreSQL.Error) -> [Socket.Address] {
            let port = configuration.port.value
            let name: Swift.String
            switch configuration.host {
            case .network(.ipv4(let address)): return [Socket.Address(.v4(address), port: .init(port))]
            case .network(.ipv6(let address)): return [Socket.Address(.v6(address), port: .init(port))]
            case .network(.ipvFuture(let literal)): throw Self.unsupportedAddressMechanism(literal, of: configuration.host)
            case .network(.registeredName(let registered)): name = registered

            case .socket(let directory):
                let socket = configuration.socket(in: directory)
                do {
                    return [.unix(try Kernel.Socket.Address.Unix(path: .init(Swift.String(socket))))]
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "the socket path \(socket): \(error)")
                }
            }
            let domain: IETF.RFC.`1035`.Domain
            do {
                domain = try IETF.RFC.`1035`.Domain(name)
            } catch {
                throw PostgreSQL.Error(kind: .connect, message: "the host \(configuration.host): \(error)")
            }
            let found: [IP.Address]
            do {
                found = try await DNS.Resolver.System().resolve(DNS.Query(name: domain))
            } catch {
                throw PostgreSQL.Error(kind: .connect, message: "the host \(configuration.host) was not found: \(error)")
            }
            return found.map { Socket.Address($0, port: .init(port)) }
        }

        static func unsupportedAddressMechanism(
            _ literal: IETF.RFC.`3986`.URI.Host.IPvFuture,
            of host: PostgreSQL.Configuration.Host
        ) -> PostgreSQL.Error {
            PostgreSQL.Error(
                kind: .connect,
                message: "the host \(host): address mechanism not supported, version \(literal.versionFlag)"
            )
        }

        static func connect(_ addresses: [Socket.Address], io: IO<Socket.Capabilities>) async throws(PostgreSQL.Error) -> Socket.Connection {
            do throws(Socket.Unreachable) {
                return try await Socket.connect(toFirstOf: addresses, io: io)
            } catch {
                guard !Task.isCancelled else { throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled") }
                throw PostgreSQL.Error(kind: .connect, message: "connecting failed: \(error)")
            }
        }

        static func secure(
            _ configuration: PostgreSQL.Configuration,
            _ connection: consuming Socket.Connection,
            addresses: [Socket.Address]
        ) async throws(PostgreSQL.Error) -> PostgreSQL.Link {
            var writer = connection.writer
            var answers = Stream.Messages(connection.reader, Decoder(phase: .encryption(.ssl)), limit: 65_536, piece: 1)
            let answer: PostgreSQL.Wire.Backend?
            do throws(PostgreSQL.Error) {
                answer = try await Self.ask(.sslRequest, of: &answers, through: &writer)
            } catch {
                await writer.close()
                await answers.surrender().close()
                throw PostgreSQL.Error(kind: .tls, message: "asking the server for TLS failed: \(error.message)")
            }
            let refusal: PostgreSQL.Error? =
                switch answer {
                // SAFETY: answers reads one byte at a time, so what a server sends after this one is read by the handshake, never as an answer.
                case .ssl(accepted: true): nil
                case .ssl(accepted: false): PostgreSQL.Error(kind: .tls, message: "the server does not accept TLS")
                case .error(let fields): PostgreSQL.Error(fields: fields)
                default: PostgreSQL.Error(kind: .tls, message: "the server closed the connection when it was asked for TLS")
                }
            if let refusal {
                await writer.close()
                await answers.surrender().close()
                throw refusal
            }
            let client: TLS.Client
            let reference: IETF.RFC.`9525`.Reference
            do throws(PostgreSQL.Error) {
                client = TLS.Client(verification: try configuration.tls.verification(), protocols: [])
                reference = try Self.reference(configuration, addresses: addresses)
            } catch {
                await writer.close()
                await answers.surrender().close()
                throw error
            }
            let secured: TLS.Connection<Stream.Prefixed<Socket.Reader>, Socket.Writer>
            do throws(TLS.Failure<Socket.Failure>) {
                secured = try await client.connect(Stream.Duplex(reader: answers.surrender(), writer: writer), to: reference)
            } catch {
                throw PostgreSQL.Error(kind: .tls, message: "the TLS handshake failed: \(error)")
            }
            let stream = secured.stream
            return PostgreSQL.Link(reader: .right(stream.reader), writer: .right(stream.writer))
        }

        static func reference(
            _ configuration: PostgreSQL.Configuration,
            addresses: [Socket.Address]
        ) throws(PostgreSQL.Error) -> IETF.RFC.`9525`.Reference {
            if configuration.tls.mode == .verified {
                try configuration.requireNamedHostForVerifiedTLS()
            }
            let literal: IP.Address?
            switch configuration.host {
            case .network(.ipv4(let address)): literal = .v4(address)
            case .network(.ipv6(let address)): literal = .v6(address)
            case .network(.ipvFuture(let future)): throw unsupportedAddressMechanism(future, of: configuration.host)

            case .network(.registeredName(let name)):
                do {
                    return .dns(try IETF.RFC.`1123`.Domain(name))
                } catch {}
                literal = nil

            case .socket: literal = nil
            }
            switch literal ?? addresses.first.flatMap(IP.Address.init) {
            case .v4(let address): return .ipv4(address)
            case .v6(let address): return .ipv6(address)
            case nil: throw PostgreSQL.Error(kind: .tls, message: "the host \(configuration.host) names no server to verify")
            }
        }
    }

    extension PostgreSQL.Link {
        mutating func start(_ configuration: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
            var startup = PostgreSQL.Wire.Startup(
                user: configuration.user,
                database: configuration.database,
                parameters: configuration.parameters
            )
            try await send([startup.message])
            var scram: Scram?
            var isProven = true
            while true {
                let message = try await receive()
                let event = try Self.step { () throws(PostgreSQL.Wire.Startup.Failure) in try startup.receive(message) }
                switch event {
                case .password:
                    let password = try Self.password(configuration)
                    try await send([try Self.step { () throws(PostgreSQL.Wire.Startup.Failure) in try startup.password(password) }])

                case .sasl(let mechanisms):
                    let name = IETF.RFC.`7677`.Mechanism.sha256.name
                    guard mechanisms.contains(name) else {
                        throw PostgreSQL.Error(
                            kind: .authentication,
                            message: "the server offers \(mechanisms.joined(separator: ", ")), and the client knows only \(name)"
                        )
                    }
                    let started = try Scram(user: configuration.user, password: try Self.password(configuration))
                    scram = started
                    isProven = false
                    try await send([
                        try Self.step { () throws(PostgreSQL.Wire.Startup.Failure) in
                            try startup.sasl(mechanism: name, data: started.initial)
                        }
                    ])

                case .challenge(let data):
                    guard var exchange = scram else {
                        throw PostgreSQL.Error(kind: .authentication, message: "a SCRAM challenge came before SCRAM began")
                    }
                    let final = try exchange.answer(data)
                    scram = exchange
                    try await send([try Self.step { () throws(PostgreSQL.Wire.Startup.Failure) in try startup.sasl(final) }])

                case .outcome(let data):
                    guard let exchange = scram else {
                        throw PostgreSQL.Error(kind: .authentication, message: "a SCRAM outcome came before SCRAM began")
                    }
                    try exchange.verify(data)
                    isProven = true

                case .key(let process, let key):
                    self.process = process
                    self.key = key

                case .ready: return

                case .authenticated:
                    guard isProven else {
                        throw PostgreSQL.Error(kind: .authentication, message: "the server did not prove that it knows the password")
                    }

                case .parameter, .notice, .negotiated: continue
                }
            }
        }

        static func step<Value>(
            _ body: () throws(PostgreSQL.Wire.Startup.Failure) -> Value
        ) throws(PostgreSQL.Error) -> Value {
            do {
                return try body()
            } catch {
                throw failure(error)
            }
        }

        static func password(_ configuration: PostgreSQL.Configuration) throws(PostgreSQL.Error) -> Swift.String {
            guard let password = configuration.password else {
                throw PostgreSQL.Error(kind: .authentication, message: "the server asks for a password, and none is configured")
            }
            return password
        }

        static func failure(_ error: PostgreSQL.Wire.Startup.Failure) -> PostgreSQL.Error {
            switch error {
            case .refused(let fields): PostgreSQL.Error(fields: fields)

            case .unsupported(.md5):
                PostgreSQL.Error(
                    kind: .authentication,
                    message: "the server asks for MD5 authentication, which this client leaves out: configure the server for SCRAM-SHA-256"
                )

            case .unsupported(let authentication):
                PostgreSQL.Error(kind: .authentication, message: "the server asks for \(authentication), which this client does not support")

            default: PostgreSQL.Error(kind: .connect, message: "the start-up failed: \(error)")
            }
        }
    }
#endif
