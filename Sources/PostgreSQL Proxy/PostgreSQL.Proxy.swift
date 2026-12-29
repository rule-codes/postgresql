#if Socket && !os(Windows)
    internal import Domain_Name_System
    internal import Domain_Name_System_ISO_9945
    internal import IETF_RFC_1035
    internal import IETF_RFC_3986
    internal import IP_Address
    internal import Ownership
    package import PostgreSQL
    package import PostgreSQL_SQL
    internal import Socket
    internal import Socket_Event
    internal import Socket_IP_Address
    internal import Synchronization

    extension PostgreSQL {
        package final class Proxy: Sendable {
            package let configuration: PostgreSQL.Configuration
            private let accepting: Task<Void, Never>
            private let state: Board

            package convenience init(to target: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                try await self.init(to: target, on: .ipv4(.loopback(port: 0)))
            }

            init(to target: PostgreSQL.Configuration, on address: Socket.Address) async throws(PostgreSQL.Error) {
                let io: IO<Socket.Capabilities>
                let listener: Socket.Listener
                do {
                    io = try IO.platform()
                    listener = try await Socket.Listener(on: address, io: io)
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "the proxy cannot listen: \(error)")
                }
                let port: IETF.RFC.`3986`.URI.Port
                do {
                    port = try Self.port(of: listener)
                } catch {
                    await listener.close()
                    throw PostgreSQL.Error(kind: .connect, message: "the proxy's listener has no port: \(error)")
                }
                let state = Board()
                self.accepting = Self.accept(Ownership.Slot(listener), state: state, io: io, upstream: target)
                self.state = state
                var configuration = target
                configuration.host = .network(.registeredName("localhost"))
                configuration.port = port
                self.configuration = configuration
            }
        }
    }

    extension PostgreSQL.Proxy {
        package var forwarded: Int { state.lock.withLock { $0.forwarded } }

        package func silence(then reception: Reception) {
            let links = state.lock.withLock { state in
                state.reception = reception
                return state.links
            }
            for link in links { link.silence() }
        }

        package func cut() async {
            let links = state.lock.withLock { state in
                defer { state.links = [] }
                return state.links
            }
            for link in links { link.close() }
            for link in links { await link.ended() }
        }

        package func hold() -> Hold {
            let hold = Hold()
            state.lock.withLock { $0.hold = hold }
            return hold
        }

        package func heal() {
            state.lock.withLock { $0.reception = .forwarded }
        }

        package func close() async {
            let links = state.lock.withLock { state in
                defer { state.links = [] }
                return state.links
            }
            for link in links { link.close() }
            accepting.cancel()
            await accepting.value
            for link in links { await link.ended() }
        }

        private static func port(of listener: borrowing Socket.Listener) throws -> IETF.RFC.`3986`.URI.Port {
            guard case .ipv4(let bound)? = try listener.address else {
                throw PostgreSQL.Error(kind: .connect, message: "it listens on no IPv4 address")
            }
            return IETF.RFC.`3986`.URI.Port(bound.port.rawValue)
        }

        private static func accept(
            _ listener: Ownership.Slot<Socket.Listener>,
            state: Board,
            io: IO<Socket.Capabilities>,
            upstream: PostgreSQL.Configuration
        ) -> Task<Void, Never> {
            Task {
                if let listener = listener.take() {
                    while !Task.isCancelled {
                        let accepted: Socket.Accepted
                        do {
                            accepted = try await listener.accept()
                        } catch {
                            break
                        }
                        let reception = state.lock.withLock { $0.reception }
                        switch reception {
                        case .refused:
                            await accepted.connection.close()

                        case .unanswered:
                            let link = Link()
                            link.silence()
                            state.lock.withLock { $0.links.append(link) }
                            link.relay(accepted.connection, to: nil, on: state)

                        case .forwarded:
                            guard let server = await Self.connect(upstream, io: io) else {
                                await accepted.connection.close()
                                continue
                            }
                            let link = Link()
                            state.lock.withLock { state in
                                state.links.append(link)
                                state.forwarded += 1
                            }
                            link.relay(accepted.connection, to: server, on: state)
                        }
                    }
                    await listener.close()
                }
            }
        }

        private static func connect(_ upstream: PostgreSQL.Configuration, io: IO<Socket.Capabilities>) async -> Socket.Connection? {
            let port = upstream.port.value
            do {
                let addresses: [Socket.Address]
                switch upstream.host {
                case .socket(let directory):
                    addresses = [.unix(try Kernel.Socket.Address.Unix(path: .init(Swift.String(upstream.socket(in: directory)))))]

                case .network(.ipv4(let address)): addresses = [Socket.Address(.v4(address), port: .init(port))]

                case .network(.ipv6(let address)): addresses = [Socket.Address(.v6(address), port: .init(port))]

                case .network(.ipvFuture): return nil

                case .network(.registeredName(let name)):
                    let domain = try IETF.RFC.`1035`.Domain(name)
                    addresses = try await DNS.Resolver.System().resolve(DNS.Query(name: domain)).map { address in
                        Socket.Address(address, port: .init(port))
                    }
                }
                return try await Socket.connect(toFirstOf: addresses, io: io)
            } catch {
                return nil
            }
        }
    }
#endif
