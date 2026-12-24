#if Socket && !os(Windows)
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        struct Column: Sendable {
            var name: String
            var declared: String
            var base: String
            var category: String
            var labels: [String]
            var length: Int?
            var required: Bool
            var generated: Bool
            var identity: String
            var defaulted: Bool
        }
    }

    extension PostgreSQL.Fill.Column {
        func value(of row: ISO.`9075`.`2`.Fragment) -> ISO.`9075`.`2`.Fragment? {
            let number: ISO.`9075`.`2`.Fragment = "((\(row)) + 1)"
            let cast = { (expression: ISO.`9075`.`2`.Fragment) -> ISO.`9075`.`2`.Fragment in "CAST(\(expression) AS \(raw: declared))" }
            guard category != "A" else { return cast("'{}'") }
            guard labels.isEmpty else {
                let values = labels.map { label -> ISO.`9075`.`2`.Fragment in "\(text: label)" }.joined(separator: ", ")
                return cast("(ARRAY[\(values)])[1 + (\(row)) % \(raw: labels.count)]")
            }
            switch base {
            case "int2", "int4", "int8", "numeric", "float4", "float8", "money", "oid": return cast(number)

            case "bool": return cast("((\(row)) % 2 = 0)")

            case "text", "varchar", "bpchar", "name", "citext":
                guard let length else { return cast("to_hex(\(number))") }
                return cast("right(to_hex(\(number)), \(raw: length))")

            case "uuid": return cast("'00000000-0000-4000-8000-' || lpad(to_hex(\(number)), 12, '0')")

            case "timestamp", "timestamptz": return cast("TIMESTAMP '2000-01-01' + make_interval(secs => \(number))")

            case "date": return cast("DATE '2000-01-01' + CAST(\(number) AS INTEGER)")

            case "time", "timetz": return cast("TIME '00:00' + make_interval(secs => \(number))")

            case "interval": return cast("make_interval(secs => \(number))")

            case "bytea": return cast("decode(lpad(to_hex(\(number)), 16, '0'), 'hex')")

            case "json", "jsonb": return cast("'{\"row\":' || \(number) || '}'")

            case "tsvector": return cast("to_hex(\(number))")

            case "inet": return cast("CAST('10.0.0.0' AS INET) + \(number)")

            default: return nil
            }
        }
    }
#endif
