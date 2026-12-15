#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import NIOPosix
    package import PostgreSQL_Wire
    internal import Synchronization

    extension PostgreSQL {
        package final class Proxy: Sendable {
            package let configuration: PostgreSQL.Configuration

            private let servers: [any Channel]
            private let state: Board

            package init(to target: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                let state = Board()
                let upstream = Upstream(host: target.host, port: Int(target.port), socket: target.socket)
                let bootstrap = ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
                    .serverChannelOption(.socketOption(.so_reuseaddr), value: 1)
                    .childChannelOption(.autoRead, value: false)
                    .childChannelInitializer { client in
                        Self.accept(client, upstream: upstream, state: state)
                    }
                let first: any Channel
                do {
                    first = try await bootstrap.bind(host: "127.0.0.1", port: 0).get()
                } catch {
                    throw PostgreSQL.Error.translated(error)
                }
                let port = first.localAddress?.port.flatMap(UInt16.init(exactly:)) ?? 0
                var servers = [first]
                do {
                    servers.append(try await bootstrap.bind(host: "::1", port: Int(port)).get())
                } catch {}
                self.servers = servers
                self.state = state
                var configuration = target
                configuration.host = "localhost"
                configuration.port = port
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

        package func heal() {
            state.lock.withLock { $0.reception = .forwarded }
        }

        package func close() async {
            let links = state.lock.withLock { state in
                defer { state.links = [] }
                return state.links
            }
            for link in links { link.close() }
            for server in servers {
                do { try await server.close() } catch {}
            }
        }

        private static func accept(
            _ client: some Channel,
            upstream: Upstream,
            state: Board
        ) -> EventLoopFuture<Void> {
            let reception = state.lock.withLock { $0.reception }
            switch reception {
            case .refused:
                return client.close()

            case .unanswered:
                let link = Link(client: client)
                link.silence()
                state.lock.withLock { $0.links.append(link) }
                return client.pipeline.addHandler(Relay(link: link))

            case .forwarded:
                let link = Link(client: client)
                state.lock.withLock { state in
                    state.links.append(link)
                    state.forwarded += 1
                }
                let bootstrap = ClientBootstrap(group: client.eventLoop)
                    .channelInitializer { server in
                        server.pipeline.addHandler(Relay(link: link, toward: client, isClient: false))
                    }
                let server =
                    if let socket = upstream.socket {
                        bootstrap.connect(unixDomainSocketPath: socket)
                    } else {
                        bootstrap.connect(host: upstream.host, port: upstream.port)
                    }
                return server.flatMap { server in
                    link.attach(server)
                    return client.pipeline.addHandler(Relay(link: link, toward: server)).flatMap {
                        client.setOption(.autoRead, value: true)
                    }
                }
                .flatMapError { _ in client.close() }
            }
        }
    }
#endif
