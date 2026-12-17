#if (PostgresNIO || Socket) && !os(Windows)
    internal import Thread
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Signal: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: fired from the synchronous Engine.Lease.release(); no await inside.
            private let state = Mutex<State>(.waiting(nil))
        }
    }

    extension PostgreSQL.Database.Signal {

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
#endif
