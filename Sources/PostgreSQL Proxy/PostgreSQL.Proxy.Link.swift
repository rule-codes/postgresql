#if Socket && !os(Windows)
    internal import Byte
    internal import Ownership
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Socket
    internal import Stream
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Link: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: the relay's tasks are added once and cancelled from close(), which is synchronous; no await inside.
            private let tasks = Mutex<[Task<Void, Never>]>([])
            private let silenced = Atomic<Bool>(false)
        }
    }

    extension PostgreSQL.Proxy.Link {
        var isSilenced: Bool { silenced.load(ordering: .acquiring) }

        func silence() {
            silenced.store(true, ordering: .releasing)
        }

        func close() {
            for task in tasks.withLock({ $0 }) { task.cancel() }
        }

        func ended() async {
            for task in tasks.withLock({ $0 }) { await task.value }
        }

        func relay(_ client: consuming Socket.Connection, to server: consuming Socket.Connection?) {
            let fromClient = Ownership.Slot(client.reader)
            let toClient = Ownership.Slot(client.writer)
            var started: [Task<Void, Never>] = []
            if let server {
                let fromServer = Ownership.Slot(server.reader)
                let toServer = Ownership.Slot(server.writer)
                started.append(Task { await self.pump(fromClient, into: toServer, isClient: true) })
                started.append(Task { await self.pump(fromServer, into: toClient, isClient: false) })
            } else {
                started.append(
                    Task {
                        await self.pump(fromClient, into: nil, isClient: true)
                        if let writer = toClient.take() { await writer.close() }
                    }
                )
            }
            tasks.withLock { $0 += started }
        }

        private func pump(
            _ source: Ownership.Slot<Socket.Reader>,
            into target: Ownership.Slot<Socket.Writer>?,
            isClient: Bool
        ) async {
            guard let reader = source.take() else { return }
            var messages = Stream.Messages(reader, PostgreSQL.Proxy.Chunk(), limit: Cardinal(UInt(1 << 20)))
            var writer = target?.take()
            while true {
                let chunk: [Byte]?
                do {
                    chunk = try await messages.next()
                } catch {
                    break
                }
                guard let chunk else { break }
                if isSilenced { continue }
                guard var open = writer.take() else { continue }
                do {
                    try await open.write(chunk.span)
                    writer = .some(open)
                } catch {
                    await open.close()
                    break
                }
            }
            if let open = writer.take() { await open.close() }
            await messages.surrender().close()
            if isClient || !isSilenced { close() }
        }
    }
#endif
