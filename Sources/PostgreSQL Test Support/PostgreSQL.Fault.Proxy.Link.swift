#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import NIOCore
    internal import Synchronization

    extension PostgreSQL.Fault.Proxy {
        /// One client connection through the proxy, and its connection to the server once there is one.
        final class Link: Sendable {
            let client: any Channel
            private let server = Mutex<(any Channel)?>(nil)
            private let silenced = Atomic<Bool>(false)

            init(client: any Channel) {
                self.client = client
            }
        }
    }

    extension PostgreSQL.Fault.Proxy.Link {
        var isSilenced: Bool { silenced.load(ordering: .acquiring) }

        func attach(_ server: any Channel) {
            self.server.withLock { $0 = server }
        }

        func silence() {
            silenced.store(true, ordering: .releasing)
        }

        func close() {
            client.close(promise: nil)
            server.withLock { $0 }?.close(promise: nil)
        }
    }
#endif
