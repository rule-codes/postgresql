#if Socket && !os(Windows)
    import PostgreSQL

    extension PostgreSQL.Fill {
        struct Reference: Sendable {
            var parent: String
            var columns: [String]
            var targets: [String]
        }
    }
#endif
