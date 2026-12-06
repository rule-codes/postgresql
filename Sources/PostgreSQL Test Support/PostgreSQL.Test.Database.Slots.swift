#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import Synchronization

    extension PostgreSQL.Test.Database {
        /// The test databases this process may still open, and the tests that wait for one to end.
        final class Slots: Sendable {
            private let state: Mutex<State>

            init(capacity: Int) {
                self.state = Mutex(State(free: capacity))
            }
        }
    }

    extension PostgreSQL.Test.Database.Slots {
        /// Takes a slot, waiting for one to be given back when none is free.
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

        /// Gives a slot back, to the test that has waited longest when one waits.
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
