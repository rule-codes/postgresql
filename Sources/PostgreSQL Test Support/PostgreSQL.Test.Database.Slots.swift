#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import Synchronization

    extension PostgreSQL.Test.Database {
        final class Slots: Sendable {
            private let state: Mutex<State>

            init(capacity: Int) {
                self.state = Mutex(State(free: capacity))
            }
        }
    }

    extension PostgreSQL.Test.Database.Slots {
        func wait() async {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                let taken = state.withLock { state in
                    guard state.free > 0 else {
                        state.waiting.append(continuation)
                        return false
                    }
                    state.free -= 1
                    return true
                }
                if taken { continuation.resume() }
            }
        }

        func signal() {
            let next: CheckedContinuation<Void, Never>? = state.withLock { state in
                guard !state.waiting.isEmpty else {
                    state.free += 1
                    return nil
                }
                return state.waiting.removeFirst()
            }
            next?.resume()
        }
    }
#endif
