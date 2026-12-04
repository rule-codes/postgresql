#if PostgresNIO && !os(Windows)
    internal import Thread_Executor
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization
    internal import Thread_Actor

    extension PostgreSQL.Database {

        /// Fires once. A wait for it is not ended by cancellation: what waits holds a connection that a body may
        /// still be using.
        final class Signal: Sendable {
            private let state = Mutex<State>(.waiting(nil))

            enum State {
                case waiting(CheckedContinuation<Void, Never>?)
                case fired
            }

            func fire() {
                let waiter: CheckedContinuation<Void, Never>? = state.withLock { state in
                    defer { state = .fired }
                    if case .waiting(let waiter) = state { return waiter }
                    return nil
                }
                waiter?.resume()
            }

            func wait() async {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    let fired = state.withLock { state in
                        if case .fired = state { return true }
                        state = .waiting(continuation)
                        return false
                    }
                    if fired { continuation.resume() }
                }
            }
        }
    }
#endif
