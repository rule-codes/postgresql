#if PostgresNIO && !os(Windows)
    public import PostgreSQL
    internal import NIOCore
    internal import NIOPosix
    internal import Synchronization

    extension PostgreSQL.Fault {
        /// A TCP proxy on this machine in front of a PostgreSQL server, which can put a ``PostgreSQL/Fault`` between
        /// a database and that server, and take it away again.
        ///
        /// A database made from ``configuration`` connects through the proxy. While no fault is put, the proxy
        /// forwards every byte both ways. ``put(_:)`` silences every connection open at that moment for good and
        /// decides what a new connection meets; ``heal()`` lets new connections through again.
        public final class Proxy: Sendable {
            /// The configuration given, pointed at the proxy: its host is `localhost`, so verified TLS checks the
            /// server's certificate against that name, and a server whose certificate is for `localhost` passes.
            public let configuration: PostgreSQL.Configuration

            private let servers: [any Channel]
            private let state: Board

            /// Starts a proxy on this machine's loopback addresses, 127.0.0.1 and ::1 where there is one, on one free
            /// port, in front of the server `target` names, over its Unix-domain socket when it names one.
            public init(to target: PostgreSQL.Configuration) async throws {
                let state = Board()
                let upstream = (host: target.host, port: target.port, socket: target.socket)
                let bootstrap = ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
                    .serverChannelOption(.socketOption(.so_reuseaddr), value: 1)
                    .childChannelOption(.autoRead, value: false)
                    .childChannelInitializer { client in
                        Self.accept(client, upstream: upstream, state: state)
                    }
                let first = try await bootstrap.bind(host: "127.0.0.1", port: 0).get()
                let port = first.localAddress?.port ?? 0
                var servers = [first]
                do {
                    servers.append(try await bootstrap.bind(host: "::1", port: port).get())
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

    extension PostgreSQL.Fault.Proxy {
        /// The fault in place, if any.
        public var fault: PostgreSQL.Fault? { state.lock.withLock { $0.fault } }

        /// How many connections the proxy has passed on to the server so far.
        public var forwarded: Int { state.lock.withLock { $0.forwarded } }

        /// Silences every connection open now, and from now on meets a new connection as `fault` says.
        public func put(_ fault: PostgreSQL.Fault) {
            let links = state.lock.withLock { state in
                state.fault = fault
                return state.links
            }
            for link in links { link.silence() }
        }

        /// Lets new connections through again. The connections silenced stay silent: what they lost is lost.
        public func heal() {
            state.lock.withLock { $0.fault = nil }
        }

        /// Closes the proxy and every connection through it.
        public func close() async {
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
            _ client: any Channel,
            upstream: (host: String, port: Int, socket: String?),
            state: Board
        ) -> EventLoopFuture<Void> {
            let fault = state.lock.withLock { $0.fault }
            switch fault {
            case .offline?:
                return client.close()

            case .frozen?:
                let link = Link(client: client)
                link.silence()
                state.lock.withLock { $0.links.append(link) }
                return client.pipeline.addHandler(Relay(link: link, toward: nil))

            case .silentDrop?, nil:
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
