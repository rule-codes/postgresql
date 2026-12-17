#if (PostgresNIO || Socket) && !os(Windows)
    internal import Synchronization

    extension PostgreSQL.Connection {
        package final class Closing: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: closed from a NIO close-future callback, which is synchronous; no await inside.
            private let state = Mutex<State>(.open(nil))
            let backend = Atomic<Int32>(0)

            package init() {}
        }
    }

    extension PostgreSQL.Connection.Closing {
        package func watch(_ fail: @escaping @Sendable () -> Void) {
            state.withLock { state in
                switch state {
                case .open: state = .open(fail)
                case .closed: fail()
                }
            }
        }

        package func withdraw() {
            state.withLock { state in
                if case .open = state { state = .open(nil) }
            }
        }

        package func close() {
            state.withLock { state in
                if case .open(let fail) = state { fail?() }
                state = .closed
            }
        }
    }
#endif
