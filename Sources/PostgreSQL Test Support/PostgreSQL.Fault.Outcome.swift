#if PostgresNIO && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Fault {
        /// How one request ended, or that it had not ended in time.
        enum Outcome: Sendable {
            case succeeded
            case failed(String)
            case hung
        }
    }

    extension PostgreSQL.Fault.Outcome {
        var succeeded: Bool {
            if case .succeeded = self { return true }
            return false
        }
    }

    extension PostgreSQL.Fault.Outcome: CustomStringConvertible {
        var description: String {
            switch self {
            case .succeeded: "succeeded"

            case .failed(let error): "failed: \(error)"

            case .hung: "no answer"
            }
        }
    }
#endif
