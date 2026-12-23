#if Socket && !os(Windows)
    import PostgreSQL

    extension PostgreSQL.Fill {
        struct Table: Sendable {
            var schema: String
            var name: String
            var columns: [Column] = []
            var keys: [[String]] = []
            var references: [Reference] = []
        }
    }

    extension PostgreSQL.Fill.Table {
        var label: String { "\(schema).\(name)" }

        func column(named name: String) -> PostgreSQL.Fill.Column? { columns.first { $0.name == name } }
    }
#endif
