#if Socket && !os(Windows)
    import PostgreSQL

    extension PostgreSQL.Fill {
        struct Reference: Sendable {
            var parent: String
            var pairs: [(column: String, target: String)] = []
        }
    }

    extension PostgreSQL.Fill.Reference {
        var columns: [String] { pairs.map(\.column) }

        func target(of column: String) -> String? { pairs.first { $0.column == column }?.target }
    }
#endif
