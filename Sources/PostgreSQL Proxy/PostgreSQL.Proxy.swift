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
            private let accepting: [Task<Void, Never>]
            private let state: Board

            package init(to target: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                let io: IO<Socket.Capabilities>
                let first: Socket.Listener
                do {
                    io = try IO.platform()
                    first = try await Socket.Listener(on: .ipv4(.loopback(port: 0)), io: io)
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "the proxy cannot listen: \(error)")
                }
                let address: Socket.Address?
                do throws(Socket.Failure) {
                    address = try first.address
                } catch {
                    await first.close()
                    throw PostgreSQL.Error(kind: .connect, message: "the proxy's listener has no address: \(error)")
                }
                guard case .ipv4(let bound)? = address else {
                    await first.close()
                    throw PostgreSQL.Error(kind: .connect, message: "the proxy's listener has no IPv4 address")
                }
                let port = bound.port
                let state = Board()
                let upstream = target
                var accepting = [Self.accept(Ownership.Slot(first), state: state, io: io, upstream: upstream)]
                do {
                    let second = try await Socket.Listener(on: .ipv6(.loopback(port: port)), io: io)
                    accepting.append(Self.accept(Ownership.Slot(second), state: state, io: io, upstream: upstream))
                } catch {}
                self.accepting = accepting
                self.state = state
                var configuration = target
                configuration.host = .network(.registeredName("localhost"))
                configuration.port = IETF.RFC.`3986`.URI.Port(port.rawValue)
                self.configuration = configuration
            }
        }
    }

    extension PostgreSQL.Proxy {
        package var reception: Reception { state.lock.withLock { $0.reception } }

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
            for task in accepting { task.cancel() }
            for task in accepting { await task.value }
            for link in links { await link.ended() }
        }

        private static func accept(
            _ listener: Ownership.Slot<Socket.Listener>,
            state: Board,
            io: IO<Socket.Capabilities>,
            upstream: PostgreSQL.Configuration
        ) -> Task<Void, Never> {
            Task {
                guard let listener = listener.take() else { return }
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
                        let server: Socket.Connection
                        do {
                            server = try await Self.connect(upstream, io: io)
                        } catch {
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

        private static func connect(_ upstream: PostgreSQL.Configuration, io: IO<Socket.Capabilities>) async throws(PostgreSQL.Error) -> Socket.Connection {
            var addresses: [Socket.Address] = []
            let port = upstream.port.value
            switch upstream.host {
            case .socket:
                guard let socket = upstream.socket else { throw PostgreSQL.Error(kind: .connect, message: "no socket") }
                do throws(Kernel.Socket.Address.Unix.Error) {
                    addresses = [.unix(try Kernel.Socket.Address.Unix(path: .init(Swift.String(socket))))]
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "\(error)")
                }

            case .network(.ipv4(let address)): addresses = [Socket.Address(.v4(address), port: .init(port))]
            case .network(.ipv6(let address)): addresses = [Socket.Address(.v6(address), port: .init(port))]

            case .network(.ipvFuture(let literal)):
                throw PostgreSQL.Error(
                    kind: .connect,
                    message: "address mechanism not supported, version \(literal.versionFlag)"
                )

            case .network(.registeredName(let name)):
                let domain: IETF.RFC.`1035`.Domain
                do throws(IETF.RFC.`1035`.Domain.Error) {
                    domain = try IETF.RFC.`1035`.Domain(name)
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "\(error)")
                }
                do throws(DNS.Resolver.System.Failure) {
                    addresses = try await DNS.Resolver.System().resolve(DNS.Query(name: domain)).map { address in
                        Socket.Address(address, port: .init(port))
                    }
                } catch {
                    throw PostgreSQL.Error(kind: .connect, message: "\(error)")
                }
            }
            do throws(Socket.Unreachable) {
                return try await Socket.connect(toFirstOf: addresses, io: io)
            } catch {
                throw PostgreSQL.Error(kind: .connect, message: "\(error)")
            }
        }
    }
#endif
