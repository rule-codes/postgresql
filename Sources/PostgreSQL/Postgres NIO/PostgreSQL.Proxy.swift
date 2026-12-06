#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import NIOPosix
    package import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL {
        /// A TCP proxy on this machine in front of a PostgreSQL server, which can silence the connections through it
        /// and decide how it meets a new one: what `PostgreSQL Test Support` puts a fault between a database and its
        /// server with.
        ///
        /// A database made from ``configuration`` connects through the proxy. Until ``silence(then:)``, the proxy
        /// forwards every byte both ways.
        package final class Proxy: Sendable {
            /// The configuration given, pointed at the proxy: its host is `localhost`, so verified TLS checks the
            /// server's certificate against that name, and a server whose certificate is for `localhost` passes.
            package let configuration: PostgreSQL.Configuration

            private let servers: [any Channel]
            private let state: Board

            /// Starts a proxy on this machine's loopback addresses, 127.0.0.1 and ::1 where there is one, on one free
            /// port, in front of the server `target` names, over its Unix-domain socket when it names one.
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
        /// How the proxy meets a new connection, if not by forwarding it.
        package var reception: Reception { state.lock.withLock { $0.reception } }

        /// How many connections the proxy has passed on to the server so far.
        package var forwarded: Int { state.lock.withLock { $0.forwarded } }

        /// Silences every connection open now for good, and from now on meets a new connection as `reception` says.
        package func silence(then reception: Reception) {
            let links = state.lock.withLock { state in
                state.reception = reception
                return state.links
            }
            for link in links { link.silence() }
        }

        /// Forwards new connections again. The connections silenced stay silent: what they lost is lost.
        package func heal() {
            state.lock.withLock { $0.reception = .forwarded }
        }

        /// Closes the proxy and every connection through it.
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
