#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL

    extension PostgreSQL.Fault {
        enum Miss: Sendable {
            case failed(String)
            case hung
        }
    }

    extension PostgreSQL.Fault.Miss: CustomStringConvertible {
        var description: String {
            switch self {
            case .failed(let error): "failed: \(error)"

            case .hung: "no answer"
            }
        }
    }
#endif
