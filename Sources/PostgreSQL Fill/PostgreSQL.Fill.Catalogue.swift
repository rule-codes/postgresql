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
            let found = try connection.fetchAll(columns) { row throws(ISO.`9075`.`3`.Error) in
                let labels = try text(at: 7, of: row)
                return (
                    id: try text(at: 0, of: row), schema: try text(at: 1, of: row), table: try text(at: 2, of: row),
                    column: PostgreSQL.Fill.Column(
                        name: try text(at: 3, of: row),
                        declared: try text(at: 4, of: row),
                        base: try text(at: 5, of: row),
                        category: try text(at: 6, of: row),
                        labels: labels.split(separator: "\u{1F}").map(String.init),
                        length: Int(try text(at: 8, of: row)),
                        required: try text(at: 9, of: row) == "true",
                        generated: try !text(at: 10, of: row).isEmpty,
                        identity: try text(at: 11, of: row),
                        defaulted: try text(at: 12, of: row) == "true"
                    )
                )
            }
            for row in found where row.table != record {
                tables[row.id, default: PostgreSQL.Fill.Table(schema: row.schema, name: row.table)].columns.append(row.column)
            }
            var keys: [String: [String: [String]]] = [:]
            let indexed = try connection.fetchAll(uniques) { row throws(ISO.`9075`.`3`.Error) in
                (table: try text(at: 0, of: row), index: try text(at: 1, of: row), column: try text(at: 2, of: row))
            }
            for row in indexed {
                keys[row.table, default: [:]][row.index, default: []].append(row.column)
            }
            for (table, indexes) in keys {
                tables[table]?.keys = indexes.sorted { $0.key < $1.key }.map(\.value)
            }
            var references: [String: [String: PostgreSQL.Fill.Reference]] = [:]
            let constrained = try connection.fetchAll(foreign) { row throws(ISO.`9075`.`3`.Error) in
                (
                    table: try text(at: 0, of: row), constraint: try text(at: 1, of: row), parent: try text(at: 2, of: row),
                    pair: (column: try text(at: 3, of: row), target: try text(at: 4, of: row))
                )
            }
            for row in constrained {
                references[row.table, default: [:]][row.constraint, default: .init(parent: row.parent)].pairs.append(row.pair)
            }
            for (table, constraints) in references {
                tables[table]?.references = constraints.sorted { $0.key < $1.key }.map(\.value)
            }
            return tables
        }

        private static func text(at position: Ordinal, of row: borrowing PostgreSQL.Row) throws(ISO.`9075`.`3`.Error) -> String {
            guard case .text(let text) = try row.value(at: position) else { return "" }
            return text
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
