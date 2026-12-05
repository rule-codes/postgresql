#if PostgresNIO && !os(Windows)
    internal import Synchronization

    extension PostgreSQL.Connection {
        /// What a connection's close reaches: the one statement that waits on the connection now.
        ///
        /// A connection of the pool outlives every statement it runs, and a callback on its close can't be taken
        /// back. So the close is watched once per connection, here, and a statement only says what fails it while
        /// it waits: nothing a statement returned is held once its wait is over.
        package final class Closing: Sendable {
            private let state = Mutex<State>(.open(nil))

            package init() {}
        }
    }

    extension PostgreSQL.Connection.Closing {
        enum State: Sendable {
            /// The connection is open; the closure fails the statement that waits, when one does.
            case open((@Sendable () -> Void)?)
            case closed
        }
    }

    extension PostgreSQL.Connection.Closing {
        /// Names what fails the statement that starts to wait. On a connection already closed it fails at once.
        package func watch(_ fail: @escaping @Sendable () -> Void) {
            state.withLock { state in
                switch state {
                case .open: state = .open(fail)
                case .closed: fail()
                }
            }
        }

        /// Forgets the statement that waited: its wait is over.
        package func withdraw() {
            state.withLock { state in
                if case .open = state { state = .open(nil) }
            }
        }

        /// The connection closed: the statement that waits fails, and so does every later one.
        package func close() {
            state.withLock { state in
                if case .open(let fail) = state { fail?() }
                state = .closed
            }
        }
    }
#endif
