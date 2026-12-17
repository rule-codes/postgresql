#if Socket && !PostgresNIO && !os(Windows)
    internal import Byte
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire

    extension PostgreSQL.Link {
        struct Outcome: Sendable {
            var columns: [PostgreSQL.Wire.Column] = []
            var rows: [[[Byte]?]] = []
            var tag: Swift.String?
            var failure: PostgreSQL.Error?
        }
    }

    extension PostgreSQL.Link.Outcome {
        var count: Int? {
            guard let tag else { return nil }
            let words: [Substring] = tag.split(separator: " ")
            guard let verb = words.first, let last = words.last, words.count > 1,
                ["INSERT", "DELETE", "UPDATE", "SELECT", "MOVE", "FETCH", "COPY", "MERGE"].contains(verb)
            else { return nil }
            return Int(last)
        }
    }
#endif
