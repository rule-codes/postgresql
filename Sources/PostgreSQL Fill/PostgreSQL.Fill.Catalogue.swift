#if Socket && !os(Windows)
    import ISO_9075_3
    import PostgreSQL
    import PostgreSQL_SQL
    import SQL
    import SQL_Migrations

    extension PostgreSQL.Fill {
        enum Catalogue {}
    }

    extension PostgreSQL.Fill.Catalogue {
        static func tables(on connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> [String: PostgreSQL.Fill.Table] {
            var tables: [String: PostgreSQL.Fill.Table] = [:]
            let record = SQL.Migrator<PostgreSQL.Database>.defaultTable.name
            for row in try rows(columns, width: 13, on: connection) {
                guard row[2] != record else { continue }
                var table = tables[row[0]] ?? PostgreSQL.Fill.Table(schema: row[1], name: row[2])
                table.columns.append(
                    PostgreSQL.Fill.Column(
                        name: row[3],
                        declared: row[4],
                        base: row[5],
                        category: row[6],
                        labels: row[7].isEmpty ? [] : row[7].split(separator: "\u{1F}").map(String.init),
                        length: Int(row[8]),
                        required: row[9] == "true",
                        generated: !row[10].isEmpty,
                        identity: row[11],
                        defaulted: row[12] == "true"
                    )
                )
                tables[row[0]] = table
            }
            var keys: [String: [String: [String]]] = [:]
            for row in try rows(uniques, width: 3, on: connection) {
                keys[row[0], default: [:]][row[1], default: []].append(row[2])
            }
            for (table, indexes) in keys {
                tables[table]?.keys = indexes.sorted { $0.key < $1.key }.map(\.value)
            }
            var references: [String: [String: PostgreSQL.Fill.Reference]] = [:]
            for row in try rows(foreign, width: 5, on: connection) {
                references[row[0], default: [:]][row[1], default: .init(parent: row[2], columns: [], targets: [])].columns.append(row[3])
                references[row[0]]?[row[1]]?.targets.append(row[4])
            }
            for (table, constraints) in references {
                tables[table]?.references = constraints.sorted { $0.key < $1.key }.map(\.value)
            }
            return tables
        }

        private static func rows(
            _ statement: ISO.`9075`.`2`.Fragment,
            width: Int,
            on connection: borrowing PostgreSQL.Connection
        ) throws(ISO.`9075`.`3`.Error) -> [[String]] {
            try connection.fetchAll(statement) { row throws(ISO.`9075`.`3`.Error) -> [String] in
                var values: [String] = []
                values.reserveCapacity(width)
                for index in 0..<width {
                    switch try row.value(at: Ordinal(UInt(index))) {
                    case .text(let text): values.append(text)
                    case .null: values.append("")
                    case let value: throw .decoding("a text, not \(value)")
                    }
                }
                return values
            }
        }

        private static var columns: ISO.`9075`.`2`.Fragment {
            """
            SELECT CAST(c.oid AS TEXT), CAST(n.nspname AS TEXT), CAST(c.relname AS TEXT), CAST(a.attname AS TEXT),
                format_type(a.atttypid, a.atttypmod), CAST(b.typname AS TEXT), CAST(b.typcategory AS TEXT),
                (SELECT string_agg(e.enumlabel, chr(31) ORDER BY e.enumsortorder) FROM pg_enum AS e WHERE e.enumtypid = b.oid),
                CASE WHEN b.typname IN ('varchar', 'bpchar') AND GREATEST(a.atttypmod, t.typtypmod) > 4
                    THEN CAST(GREATEST(a.atttypmod, t.typtypmod) - 4 AS TEXT) END,
                CAST(a.attnotnull OR t.typnotnull AS TEXT), CAST(a.attgenerated AS TEXT), CAST(a.attidentity AS TEXT),
                CAST(a.atthasdef AS TEXT)
            FROM pg_class AS c
            JOIN pg_namespace AS n ON n.oid = c.relnamespace
            JOIN pg_attribute AS a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
            JOIN pg_type AS t ON t.oid = a.atttypid
            JOIN pg_type AS b ON b.oid = CASE WHEN t.typtype = 'd' THEN t.typbasetype ELSE t.oid END
            WHERE c.relkind IN ('r', 'p') AND NOT c.relispartition AND n.nspname = ANY(current_schemas(false))
            ORDER BY n.nspname, c.relname, a.attnum
            """
        }

        private static var uniques: ISO.`9075`.`2`.Fragment {
            """
            SELECT CAST(i.indrelid AS TEXT), CAST(i.indexrelid AS TEXT), CAST(a.attname AS TEXT)
            FROM pg_index AS i
            CROSS JOIN LATERAL unnest(CAST(i.indkey AS SMALLINT[])) WITH ORDINALITY AS k(number, position)
            JOIN pg_attribute AS a ON a.attrelid = i.indrelid AND a.attnum = k.number
            WHERE i.indisunique
            ORDER BY i.indexrelid, k.position
            """
        }

        private static var foreign: ISO.`9075`.`2`.Fragment {
            """
            SELECT CAST(f.conrelid AS TEXT), CAST(f.conname AS TEXT), CAST(f.confrelid AS TEXT), CAST(a.attname AS TEXT),
                CAST(p.attname AS TEXT)
            FROM pg_constraint AS f
            CROSS JOIN LATERAL unnest(f.conkey, f.confkey) WITH ORDINALITY AS k(number, target, position)
            JOIN pg_attribute AS a ON a.attrelid = f.conrelid AND a.attnum = k.number
            JOIN pg_attribute AS p ON p.attrelid = f.confrelid AND p.attnum = k.target
            WHERE f.contype = 'f' AND f.conparentid = 0
            ORDER BY f.conname, k.position
            """
        }
    }
#endif
