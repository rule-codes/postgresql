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
            // SAFETY: the relay's tasks are added once and cancelled from close(), which is synchronous; no await inside.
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

        func relay(_ client: consuming Socket.Connection, to server: consuming Socket.Connection?, on board: PostgreSQL.Proxy.Board) {
            let fromClient = Ownership.Slot(client.reader)
            let toClient = Ownership.Slot(client.writer)
            var started: [Task<Void, Never>] = []
            if let server {
                let fromServer = Ownership.Slot(server.reader)
                let toServer = Ownership.Slot(server.writer)
                let answering = Task { _ = await self.pump(fromServer, into: toClient, on: nil) }
                started.append(answering)
                started.append(
                    Task {
                        guard let hold = await self.pump(fromClient, into: toServer, on: board) else { return }
                        await answering.value
                        hold.processed()
                    }
                )
            } else {
                started.append(
                    Task {
                        _ = await self.pump(fromClient, into: nil, on: board)
                        if let writer = toClient.take() { await writer.close() }
                    }
                )
            }
            tasks.withLock { $0 += started }
        }

        private func pump(
            _ source: Ownership.Slot<Socket.Reader>,
            into target: Ownership.Slot<Socket.Writer>?,
            on board: PostgreSQL.Proxy.Board?
        ) async -> PostgreSQL.Proxy.Hold? {
            var hold: PostgreSQL.Proxy.Hold?
            if let reader = source.take() {
                var messages = Stream.Messages(reader, PostgreSQL.Proxy.Chunk(), limit: 1_048_576)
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
                    if let held = board?.taking(chunk) {
                        hold = held
                        await held.pass()
                    }
                    if var open = writer.take() {
                        do {
                            try await open.write(chunk.span)
                            writer = .some(open)
                        } catch {
                            await open.close()
                            break
                        }
                    }
                }
                if let open = writer.take() { await open.close() }
                await messages.surrender().close()
                if hold == nil, board != nil || !isSilenced { close() }
            }
            return hold
        }
    }
#endif
