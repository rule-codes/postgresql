#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Link: Sendable {
            let client: any Channel
            // swift-linter:disable:next lock without reason
            // REASON: attached and closed from NIO channel handlers, which are synchronous; no await inside.
            private let server = Mutex<(any Channel)?>(nil)
            private let silenced = Atomic<Bool>(false)

            init(client: some Channel) {
                self.client = client
            }
        }
    }

    extension PostgreSQL.Proxy.Link {
        var isSilenced: Bool { silenced.load(ordering: .acquiring) }

        func attach(_ server: some Channel) {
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
