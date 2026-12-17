#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Pool: Sendable {
            let size: Int
            // swift-linter:disable:next lock without reason
            // REASON: taken and released on lease paths and from cancellation handlers and timers, which are synchronous; no await inside.
            private let state = Mutex(State())

            init(size: Int) {
                self.size = max(1, size)
            }
        }
    }

    extension PostgreSQL.Database.Pool {

        func take(within timeout: Duration, clock: any _Concurrency.Clock<Duration>) async -> Handoff {
            let id = state.withLock { state in
                defer { state.next += 1 }
                return state.next
            }
            let timer = Task {
                do { try await clock.sleep(for: timeout) } catch { return }
                self.resume(id, with: .expired)
            }
            defer { timer.cancel() }
            return await withTaskCancellationHandler {
                await withCheckedContinuation { (continuation: CheckedContinuation<Handoff, Never>) in
                    let now: Handoff? = state.withLock { state in
                        if state.closed { return .closed }
                        if Task.isCancelled { return .cancelled }
                        if let session = state.idle.popLast() { return .session(session) }
                        if state.count < size {
                            state.count += 1
                            return .slot
                        }
                        state.waiters.append((id, continuation))
                        return nil
                    }
                    if let now { continuation.resume(returning: now) }
                }
            } onCancel: {
                self.resume(id, with: .cancelled)
            }
        }

        private func resume(_ id: Int, with handoff: Handoff) {
            let waiter = state.withLock { state in
                state.waiters.firstIndex { $0.id == id }.map { state.waiters.remove(at: $0).continuation }
            }
            waiter?.resume(returning: handoff)
        }

        func release(_ session: PostgreSQL.Session?) {
            let healthy = session.map { !$0.isBroken } ?? false
            let (waiter, handoff, closing): (CheckedContinuation<Handoff, Never>?, Handoff, PostgreSQL.Session?) = state.withLock { state in
                if !state.closed, !state.waiters.isEmpty {
                    let waiter = state.waiters.removeFirst().continuation
                    if healthy, let session { return (waiter, .session(session), nil) }
                    return (waiter, .slot, session)
                }
                if healthy, !state.closed, let session {
                    state.idle.append(session)
                    return (nil, .slot, nil)
                }
                state.count -= 1
                return (nil, .slot, session)
            }
            waiter?.resume(returning: handoff)
            if let closing { Task { await closing.close() } }
        }

        func drain() -> [PostgreSQL.Session] {
            state.withLock { state in
                state.closed = true
                defer { state.idle = [] }
                return state.idle
            }
        }

        func close() async {
            let (idle, waiters) = state.withLock { state in
                state.closed = true
                state.count -= state.idle.count
                defer {
                    state.idle = []
                    state.waiters = []
                }
                return (state.idle, state.waiters.map(\.continuation))
            }
            for waiter in waiters { waiter.resume(returning: .closed) }
            for session in idle { await session.close() }
        }
    }
#endif
