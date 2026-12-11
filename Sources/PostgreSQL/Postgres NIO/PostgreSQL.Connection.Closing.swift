#if PostgresNIO && !os(Windows)
    internal import Synchronization

    extension PostgreSQL.Connection {
        package final class Closing: Sendable {
            private let state = Mutex<State>(.open(nil))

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
