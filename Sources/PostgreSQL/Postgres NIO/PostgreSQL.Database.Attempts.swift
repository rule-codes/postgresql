#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Logging
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Attempts: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: failures are counted from the synchronous log handler and waiters leave from a cancellation handler; no await inside.
            private let state = Mutex(State())
        }
    }

    extension PostgreSQL.Database.Attempts {
        private struct State {
            var failures = 0
            var waiters: [Int: CheckedContinuation<Void, Never>] = [:]
            var next = 0
        }

        var failures: Int { state.withLock { $0.failures } }

        func failed() {
            let waiters = state.withLock { state in
                state.failures += 1
                defer { state.waiters = [:] }
                return state.waiters.values
            }
            for waiter in waiters { waiter.resume() }
        }

        func failure(after count: Int) async {
            let id = state.withLock { state in
                defer { state.next += 1 }
                return state.next
            }
            await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    let resume = state.withLock { state in
                        if state.failures > count || Task.isCancelled { return true }
                        state.waiters[id] = continuation
                        return false
                    }
                    if resume { continuation.resume() }
                }
            } onCancel: {
                let waiter = state.withLock { $0.waiters.removeValue(forKey: id) }
                waiter?.resume()
            }
        }
    }
#endif
