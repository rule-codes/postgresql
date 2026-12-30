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
            // SAFETY: each use holds the lock for a few synchronous lines; no await inside.
            let relaying = Mutex(Relaying())
            private let silenced = Atomic<Bool>(false)
        }
    }

    extension PostgreSQL.Proxy.Link {

        var isSilenced: Bool { silenced.load(ordering: .acquiring) }

        func silence() {
            silenced.store(true, ordering: .releasing)
        }

        func end() async {
            cancel()
            for task in relaying.withLock({ $0.tasks }) { await task.value }
        }

        private func cancel() {
            let tasks = relaying.withLock { relaying in
                relaying.isEnded = true
                return relaying.tasks
            }
            for task in tasks { task.cancel() }
        }

        func relay(_ client: consuming Socket.Connection, to server: consuming Socket.Connection?, on board: PostgreSQL.Proxy.Board) {
            let fromClient = Ownership.Slot(client.reader)
            let toClient = Ownership.Slot(client.writer)
            if let server {
                let fromServer = Ownership.Slot(server.reader)
                let toServer = Ownership.Slot(server.writer)
                start {
                    let answering = Task { _ = await self.pump(fromServer, into: toClient, on: nil) }
                    let asking = Task {
                        guard let hold = await self.pump(fromClient, into: toServer, on: board) else { return }
                        await answering.value
                        hold.processed()
                    }
                    return [answering, asking]
                }
            } else {
                start { [Task { _ = await self.pump(fromClient, into: toClient, on: nil) }] }
            }
        }

        private func start(_ tasks: () -> [Task<Void, Never>]) {
            relaying.withLock { relaying in
                guard !relaying.isEnded else { return }
                relaying.tasks = tasks()
            }
        }

        private func pump(
            _ source: Ownership.Slot<Socket.Reader>,
            into target: Ownership.Slot<Socket.Writer>,
            on board: PostgreSQL.Proxy.Board?
        ) async -> PostgreSQL.Proxy.Hold? {
            let hold = await copy(source, into: target, on: board)
            if hold == nil, board != nil || !isSilenced { cancel() }
            return hold
        }

        private func copy(
            _ source: Ownership.Slot<Socket.Reader>,
            into target: Ownership.Slot<Socket.Writer>,
            on board: PostgreSQL.Proxy.Board?
        ) async -> PostgreSQL.Proxy.Hold? {
            var hold: PostgreSQL.Proxy.Hold?
            if let reader = source.take() {
                var messages = Stream.Messages(reader, PostgreSQL.Proxy.Chunk(), limit: 1_048_576)
                var writer = target.take()
                while !Task.isCancelled {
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
                        } catch {}
                    }
                }
            }
            return hold
        }
    }
#endif
