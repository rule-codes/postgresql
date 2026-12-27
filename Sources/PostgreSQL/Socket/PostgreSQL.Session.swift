#if Socket && !os(Windows)
    internal import Byte
    internal import Ownership
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL {
        final class Session: Sendable {
            let slot: Ownership.Slot<PostgreSQL.Link>
            let process: Int32
            let key: [Byte]
            private let broken = Atomic<Bool>(false)

            init(_ link: consuming PostgreSQL.Link) {
                self.process = link.process
                self.key = link.key
                self.slot = Ownership.Slot(link)
            }
        }
    }

    extension PostgreSQL.Session {
        var isBroken: Bool { broken.load(ordering: .acquiring) }

        func breaks() {
            broken.store(true, ordering: .releasing)
        }

        func take() throws(PostgreSQL.Error) -> PostgreSQL.Link {
            guard !isBroken, let link = slot.take() else {
                throw PostgreSQL.Error(kind: .closed, message: "the connection closed before the server answered")
            }
            return link
        }

        func close() async {
            if let link = slot.take() { await link.close() }
        }
    }
#endif
